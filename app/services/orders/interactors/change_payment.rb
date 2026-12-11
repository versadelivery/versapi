module Orders
  module Interactors
    # Troca/edita o pagamento de um pedido em qualquer status (1 forma ou 2 formas) e refaz o valor do pedido com
    # o acréscimo/desconto de cada forma. Também refaz o pagamento quando os itens mudam (o valor muda junto).
    class ChangePayment
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        parts = raw_parts
        method = params[:payment_method].presence
        change_for_given = params.key?(:change_for)
        return unless parts.any? || method || change_for_given || items_changed? || context.order_type_changed

        order.reload
        context.fail!(message: "Pedido cancelado não pode ter o pagamento alterado") if order.cancelled? && (parts.any? || method || change_for_given)
        context.fail!(message: "Esta loja não aceita pagamento dividido") if parts.any? && !order.shop.shop_payment_config&.allow_split_payment
        stale = stale_transactions
        apply(parts, method) if parts.any? || method || items_changed? || context.order_type_changed
        sync_change_for!(change_for_given)
        order.reload.resync_cash_register_payment!
        drop_stale(stale)
        context.order = order.reload
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(message: e.message)
      end

      private

      def items_changed?
        %i[items new_items removed_item_ids].any? { |key| params[key].present? }
      end

      def raw_parts
        Array(params[:payments]).map do |entry|
          entry = entry.to_h.with_indifferent_access
          { payment_method: entry[:payment_method].to_s, amount: parse_amount(entry[:amount]) }
        end
      end

      def apply(parts, method)
        if parts.any?
          apply_split(parts)
        elsif method
          apply_single(method)
        elsif order.order_payments.any?
          apply_split(Orders::PaymentPlan.rescale(Orders::PaymentPlan.current_shares(order), order.base_total))
        else
          apply_single(order.payment_method)
        end
      end

      def apply_single(method)
        context.fail!(message: "Forma de pagamento inválida") unless Order.payment_methods.key?(method.to_s)

        order.order_payments.destroy_all
        adjustment = Orders::PaymentPlan.adjustment(order, method)
        order.update!(payment_method: method, payment_adjustment_amount: adjustment, total_price: total_with(adjustment))
      end

      def apply_split(parts)
        validate_split!(parts)
        planned = Orders::PaymentPlan.split(order, parts)
        context.fail!(message: "A soma dos pagamentos precisa ser igual ao valor do pedido (#{money(order.base_total)})") unless planned

        adjustment = planned.sum { |part| part[:adjustment_amount] }
        order.update!(cash_register_transaction_id: nil)
        order.order_payments.destroy_all
        planned.each do |part|
          order.order_payments.create!(payment_method: part[:payment_method], amount: part[:amount], adjustment_amount: part[:adjustment_amount])
        end
        order.update!(payment_method: planned.first[:payment_method], payment_adjustment_amount: adjustment, total_price: total_with(adjustment))
      end

      def validate_split!(parts)
        context.fail!(message: "Informe exatamente 2 formas de pagamento") unless parts.size == 2
        methods = parts.map { |part| part[:payment_method] }
        context.fail!(message: "As duas formas de pagamento devem ser diferentes") unless methods.uniq.size == 2
        context.fail!(message: "Esta forma de pagamento não pode ser dividida") unless methods.all? { |m| Orders::Interactors::ValidatePayment::SPLIT_METHODS.include?(m) }
        context.fail!(message: "Valores do pagamento inválidos") unless parts.all? { |part| part[:amount].positive? }
      end

      # Total vindo do painel (itens editados) só vale quando o pagamento não foi trocado nesta chamada
      def total_with(adjustment)
        return params[:total].to_d if params[:total].present? && !explicit_payment?

        [ order.base_total + adjustment, 0 ].max
      end

      def explicit_payment?
        raw_parts.any? || params[:payment_method].present?
      end

      def parse_amount(value)
        BigDecimal(value.to_s.tr(",", "."))
      rescue ArgumentError
        BigDecimal("0")
      end

      def parse_optional_amount(value)
        BigDecimal(value.to_s.strip.tr(",", "."))
      rescue ArgumentError
        nil
      end

      def sync_change_for!(explicit)
        order.order_payments.reload
        cash_due = order.cash_payment_amount
        if cash_due.nil?
          order.update!(change_for: nil) if order.change_for.present?
          return
        end

        if explicit
          raw = params[:change_for]
          if raw.blank?
            order.update!(change_for: nil)
          else
            value = parse_optional_amount(raw)
            context.fail!(message: Orders::Interactors::ApplyChangeFor::ERROR_INVALID) if value.nil? || !value.positive?
            context.fail!(message: Orders::Interactors::ApplyChangeFor::ERROR_TOO_LOW) if value.round(2) < cash_due.round(2)
            order.update!(change_for: value.round(2))
          end
        elsif order.change_for.present? && order.change_for.to_d < cash_due
          order.update!(change_for: nil)
        end
      end

      def money(value)
        format("R$ %.2f", value).tr(".", ",")
      end

      # Entradas de caixa do pagamento antigo: as que não forem reaproveitadas saem, para o caixa não somar em dobro
      def stale_transactions
        ([ order.cash_register_transaction ] + order.order_payments.map(&:cash_register_transaction)).compact.uniq
      end

      def drop_stale(stale)
        register = order.shop.current_cash_register
        keep = [ order.cash_register_transaction_id, *order.order_payments.pluck(:cash_register_transaction_id) ].compact
        stale.each do |transaction|
          next if keep.include?(transaction.id) || register.nil? || transaction.cash_register_id != register.id

          transaction.destroy
        end
      end
    end
  end
end
