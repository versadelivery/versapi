module Reports
  module Interactors
    class CalculateStatement
      include Interactor
      include SentryCapturable

      delegate :shop, :date, :start_date, :end_date, :start_time, :end_time, to: :context

      PAYMENT_LABELS = {
        "cash" => "Dinheiro", "debit" => "Débito", "credit" => "Crédito",
        "manual_pix" => "PIX Direto", "asaas_pix" => "PIX Automático",
        "store_credit" => "Fiado / a receber", "food_voucher" => "Vale alimentação / refeição",
        "split" => "Dividido (2 formas)"
      }.freeze
      PIX_METHODS = %w[manual_pix asaas_pix].freeze
      # "pix" agrupa PIX Direto + PIX Automático; "all"/vazio = sem filtro
      FILTERS = (PAYMENT_LABELS.keys + [ "pix" ]).freeze
      FILTER_ORDER = %w[all cash debit credit pix manual_pix asaas_pix store_credit food_voucher split].freeze
      FILTER_LABELS = PAYMENT_LABELS.merge("pix" => "PIX (todos)", "all" => "Todos").freeze

      def call
        validate_params!
        first_day = Date.iso8601(start_date.presence || date)
        last_day = Date.iso8601(end_date.presence || start_date.presence || date)
        from, to = period_for(first_day, last_day)
        all_orders = shop.orders.includes(:order_items, :order_payments)
                         .where("#{Order::REPORT_AT_SQL} >= ? AND #{Order::REPORT_AT_SQL} < ?", from, to)
                         .where.not(status: :cancelled)
                         .to_a
        orders = filter_by_payment(all_orders)

        context.period = { start_date: first_day.iso8601, end_date: last_day.iso8601, start_time: start_time.presence || "00:00", end_time: end_time.presence || "23:59", full_day: start_time.blank?, payment_method: payment_filter || "all" }
        context.payment_methods = summarize_payment_methods(all_orders)
        context.items = summarize_items(orders)
        context.payment_groups = summarize_payment_groups(orders)
        context.summary = summarize_orders(orders)
      rescue ArgumentError => e
        capture_and_fail!(e, message: "Parâmetros do extrato inválidos: #{e.message}")
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def payment_filter
        value = context.payment_method.to_s.strip.presence
        value unless value == "all"
      end

      def filter_by_payment(orders)
        return orders unless payment_filter

        methods = payment_filter == "pix" ? PIX_METHODS : [ payment_filter ]
        orders.select { |order| methods.include?(method_of(order)) }
      end

      # Pedido dividido em 2 formas vira o tipo "split" (não entra nos blocos de cada forma)
      def method_of(order)
        order.order_payments.any? ? "split" : order.payment_method
      end

      def summarize_payment_methods(orders)
        FILTER_ORDER.map do |key|
          methods = key == "pix" ? PIX_METHODS : [ key ]
          matching = key == "all" ? orders : orders.select { |order| methods.include?(method_of(order)) }
          { method: key, label: FILTER_LABELS[key], order_count: matching.size, total_revenue: matching.sum { |order| order.total_price.to_d }.to_f.round(2) }
        end
      end

      def validate_params!
        context.fail!(error: "Forma de pagamento inválida") if payment_filter && !FILTERS.include?(payment_filter)
        context.fail!(error: "Shop é obrigatório") if shop.nil?
        context.fail!(error: "Data é obrigatória") if date.blank? && start_date.blank?
        context.fail!(error: "Intervalo de datas inválido") if start_date.present? && end_date.present? && Date.iso8601(end_date) < Date.iso8601(start_date)
        context.fail!(error: "Informe os horários inicial e final") if start_time.present? != end_time.present?
        [ start_time, end_time ].compact.each do |value|
          context.fail!(error: "Horário inválido") unless value.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d\z/)
        end
      end

      def period_for(first_day, last_day)
        return [ first_day.in_time_zone.beginning_of_day, last_day.next_day.in_time_zone.beginning_of_day ] if start_time.blank?

        from = Time.zone.parse("#{first_day.iso8601} #{start_time}")
        to = Time.zone.parse("#{last_day.iso8601} #{end_time}")
        to += 1.day if to <= from
        [ from, to + 1.minute ]
      end

      GROUP_ORDER = %w[cash pix credit debit food_voucher store_credit].freeze
      GROUP_LABELS = { "cash" => "Dinheiro", "pix" => "Pix", "credit" => "Cartão de crédito", "debit" => "Cartão de débito",
                       "food_voucher" => "Vale alimentação / refeição", "store_credit" => "Fiado / a receber", "split" => "Dividido (2 formas)", "unknown" => "Não informado" }.freeze

      def group_key(order)
        method = method_of(order).presence
        return "pix" if PIX_METHODS.include?(method)

        method || "unknown"
      end

      # Um bloco por tipo de pagamento: nº de vendas, itens (qtd × preço médio = total), total e ticket médio.
      # Os 6 tipos (incl. fiado) sempre aparecem, mesmo zerados; "não informado" só quando houver vendas.
      def summarize_payment_groups(orders)
        by_key = orders.group_by { |order| group_key(order) }
        keys = payment_filter ? [ payment_filter.in?(PIX_METHODS) || payment_filter == "pix" ? "pix" : payment_filter ] : GROUP_ORDER.dup
        keys += (by_key.keys - keys) unless payment_filter
        keys.map do |key|
          group_orders = by_key[key] || []
          items = summarize_items(group_orders)
          total = group_orders.sum { |order| order.total_price.to_d }
          { method: key, label: GROUP_LABELS[key] || key, order_count: group_orders.size, items: items.map { |row| row.except(:payments) },
            items_total: items.sum { |row| row[:revenue] }.round(2), delivery_fees: group_orders.sum { |order| order.delivery_fee.to_d }.to_f.round(2),
            delivery_fee_items: delivery_fee_items(group_orders), payment_breakdown: payment_breakdown(key, group_orders),
            total_revenue: total.to_f.round(2), average_ticket: group_orders.empty? ? 0.0 : (total / group_orders.size).to_f.round(2) }
        end
      end

      # Só no bloco "dividido": quanto entrou em cada forma de pagamento
      def payment_breakdown(key, orders)
        return [] unless key == "split"

        orders.flat_map(&:order_payments).group_by(&:payment_method).map do |method, parts|
          { method: method, label: PAYMENT_LABELS[method] || method, amount: parts.sum { |p| p.amount.to_d }.to_f.round(2) }
        end
      end

      # Taxas de entrega discriminadas por valor: "5 taxas de R$ 2,00 = R$ 10,00".
      def delivery_fee_items(orders)
        orders.map { |order| order.delivery_fee.to_d }.select(&:positive?).tally.sort.map do |amount, count|
          { amount: amount.to_f.round(2), count: count, total: (amount * count).to_f.round(2) }
        end
      end

      def summarize_items(orders)
        grouped = {}
        orders.each do |order|
          items_total = order.order_items.sum { |item| item.total_price.to_d }
          next if items_total.zero?

          # Distribui os ajustes do pedido relacionados aos produtos proporcionalmente,
          # preservando a forma de pagamento de cada pedido.
          product_adjustment = order.total_price.to_d - order.delivery_fee.to_d - items_total
          order.order_items.each do |item|
            unit = item.weight_per_kg? ? "kg" : (item.weight_per_g? ? "g" : "un.")
            key = [ item.name.to_s, unit ]
            row = grouped[key] ||= { name: item.name.to_s, quantity: 0.0, unit: unit, revenue: 0.0, payments: Hash.new { |h, k| h[k] = { label: PAYMENT_LABELS[k] || k || "Não informado", quantity: 0.0, revenue: 0.0 } } }
            quantity = item.weighed? ? item.total_weight.to_d : (item.quantity || 1).to_d
            allocated_adjustment = product_adjustment * item.total_price.to_d / items_total
            final_revenue = item.total_price.to_d + allocated_adjustment
            payment_method = method_of(order).presence || "unknown"
            payment = row[:payments][payment_method]
            row[:quantity] += quantity
            row[:revenue] += final_revenue
            payment[:quantity] += quantity
            payment[:revenue] += final_revenue
          end
        end
        grouped.values.map do |row|
          row[:unit_price] = row[:quantity].positive? ? (row[:revenue] / row[:quantity]).to_f.round(2) : 0.0
          row[:quantity] = row[:quantity].to_f.round(3)
          row[:revenue] = row[:revenue].to_f.round(2)
          row[:payments] = row[:payments].map { |key, value| { method: key, label: value[:label], quantity: value[:quantity].to_f.round(3), revenue: value[:revenue].to_f.round(2) } }
          row
        end.sort_by { |row| -row[:revenue] }
      end

      def summarize_orders(orders)
        items = orders.sum { |order| order.order_items.sum { |item| item.total_price.to_d } }
        delivery = orders.sum { |order| order.delivery_fee.to_d }
        { order_count: orders.size, item_revenue: (items + orders.sum { |o| o.total_price.to_d - o.delivery_fee.to_d - o.order_items.sum { |i| i.total_price.to_d } }).to_f.round(2),
          delivery_fees: delivery.to_f.round(2), total_revenue: orders.sum { |order| order.total_price.to_d }.to_f.round(2),
          # Faturamento = entregues (pagas ou não); recebido = as que já tiveram a baixa; a receber = as que ainda não
          received_total: orders.select(&:paid_at).sum { |order| order.total_price.to_d }.to_f.round(2),
          receivable_total: orders.reject(&:paid_at).sum { |order| order.total_price.to_d }.to_f.round(2),
          total_item_quantity: orders.sum { |order| order.order_items.sum { |item| item.weighed? ? item.total_weight.to_d : (item.quantity || 1).to_d } }.round(3).to_f }
      end
    end
  end
end
