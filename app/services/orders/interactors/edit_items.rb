module Orders
  module Interactors
    class EditItems
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        return context.fail!(message: "Pedido não encontrado") unless order
        return unless params[:items].present?

        begin
          validate_quantities

          ActiveRecord::Base.transaction do
            update_order_items
            recalculate_order_total
            order.reload
          end
        # A recusa de validate_quantities sai com a mensagem limpa
        rescue Interactor::Failure
          raise
        rescue ActiveRecord::RangeError
          context.fail!(message: OrderItems::QuantityCheck::OUT_OF_RANGE)
        rescue => e
          context.fail!(message: "Erro ao editar itens: #{e.message}")
        end
      end

      private

      def validate_quantities
        params[:items].each do |item_data|
          next unless item_data[:quantity].present? || item_data[:weight].present?

          order_item = order.order_items.find_by(id: item_data[:id])
          next unless order_item

          message = OrderItems::QuantityCheck.call(
            quantity: item_data[:quantity].presence || order_item.quantity,
            weight: item_data[:weight], name: order_item.name, weighed: order_item.weighed?
          )
          context.fail!(message: message) if message
        end
      end

      def update_order_items
        params[:items].each do |item_data|
          item_id = item_data[:id]
          order_item = order.order_items.find_by(id: item_id)

          next unless order_item

          # Atualizar quantidade
          if item_data[:quantity].present?
            order_item.update!(quantity: item_data[:quantity])
          end

          # Atualizar peso (itens vendidos por kg/g)
          if item_data[:weight].present?
            update_item_weight(order_item, item_data[:weight], item_data[:weight_confirmed])
          end

          # Atualizar observação
          if item_data[:observation].present?
            order_item.update!(observation: item_data[:observation])
          end

          # Atualizar extras
          if item_data.key?(:extras_ids)
            update_item_extras(order_item, item_data[:extras_ids])
          end

          # Atualizar métodos de preparo
          if item_data.key?(:prepare_methods_ids)
            update_item_prepare_methods(order_item, item_data[:prepare_methods_ids])
          end

          # Atualizar passos
          if item_data.key?(:steps)
            update_item_steps(order_item, item_data[:steps])
          end

          # Peso, extras e passos mudam o valor do item
          OrderItems::Interactors::CalculateTotal.call!(order_item: order_item.reload)
        end
      end

      # weight_confirmed marca a linha como conferida (peso lido da etiqueta da balança); nunca é desfeito por aqui
      def update_item_weight(order_item, weight, confirmed = nil)
        unless order_item.weight_per_kg? || order_item.weight_per_g?
          raise "O item '#{order_item.name}' não é vendido por peso"
        end
        raise "O peso deve ser maior que zero" unless weight.to_d.positive?

        confirmed = ActiveModel::Type::Boolean.new.cast(confirmed)
        # Preserva o peso pedido originalmente (via de produção) antes de sobrescrever pelo peso real (via do cliente)
        original_requested_weight = order_item.requested_weight || order_item.weight
        original_requested_total = order_item.requested_weight.present? ? order_item.requested_weight_total : order_item.weight_total
        # Peso digitado/lido pela equipe no ajuste é o das unidades juntas (etiqueta): não multiplica pela quantidade
        order_item.update!(
          weight: weight,
          requested_weight: original_requested_weight,
          requested_weight_total: original_requested_total,
          weight_confirmed: confirmed || order_item.weight_confirmed,
          weight_total: order_item.weight_total || confirmed || order_item.weight != weight.to_d
        )
      end

      # Extras, modos de preparo e etapas são editados por diferença: o que continua selecionado mantém o
      # registro (e o nome/preço de quando o pedido foi feito), só o que mudou é criado/removido. Registros
      # cujo item do catálogo foi apagado (id nulo) não aparecem na tela e são preservados.
      def update_item_extras(order_item, extras_ids)
        wanted = normalize_ids(extras_ids)
        return if nothing_to_do?(order_item, wanted)

        extras = catalog_scope!(order_item).catalog_item_extras.where(id: wanted).index_by { |extra| extra.id.to_s }
        raise "Adicional não encontrado para este item (ele pode ter sido removido do cardápio)" if (wanted - extras.keys).any?

        current = order_item.order_item_extras.to_a
        current.each { |row| row.destroy! if row.catalog_item_extra_id && !wanted.include?(row.catalog_item_extra_id.to_s) }

        present = current.filter_map { |row| row.catalog_item_extra_id&.to_s }
        (wanted - present).each do |id|
          extra = extras.fetch(id)
          order_item.order_item_extras.create!(catalog_item_extra: extra, name: extra.name, price: extra.price)
        end
      end

      def update_item_prepare_methods(order_item, method_ids)
        raw_ids = Array(method_ids).map(&:to_s).reject(&:blank?)
        wanted = raw_ids.uniq
        return if nothing_to_do?(order_item, wanted)

        catalog_item = catalog_scope!(order_item)

        if catalog_item.prepare_methods_limit.present?
          raise "Selecione cada modo de preparo apenas uma vez" if wanted.length != raw_ids.length
          if wanted.length > catalog_item.prepare_methods_limit
            raise "Este item permite selecionar no máximo #{catalog_item.prepare_methods_limit} modo(s) de preparo"
          end
        end

        methods = catalog_item.catalog_item_prepare_methods.where(id: wanted).index_by { |method| method.id.to_s }
        raise "Modo de preparo não encontrado para este item (ele pode ter sido removido do cardápio)" if (wanted - methods.keys).any?

        current = order_item.order_item_prepare_methods.to_a
        current.each do |row|
          row.destroy! if row.catalog_item_prepare_method_id && !wanted.include?(row.catalog_item_prepare_method_id.to_s)
        end

        present = current.filter_map { |row| row.catalog_item_prepare_method_id&.to_s }
        (wanted - present).each do |id|
          method = methods.fetch(id)
          order_item.order_item_prepare_methods.create!(catalog_item_prepare_method: method, name: method.name)
        end
      end

      def update_item_steps(order_item, steps_data)
        return if nothing_to_do?(order_item, Array(steps_data))

        catalog_item = catalog_scope!(order_item)
        choices = resolve_step_choices!(catalog_item, steps_data)
        current = order_item.order_item_steps.to_a

        # Linhas com a opção apagada do cardápio (option id nulo) não podem ser reescolhidas pela tela:
        # são preservadas e contam como etapa preenchida, a menos que o usuário escolha outra opção
        orphaned_step_ids = current.select { |row| row.catalog_item_step_id && row.catalog_item_step_option_id.nil? }.map(&:catalog_item_step_id)
        validate_required_steps!(catalog_item, choices.keys | orphaned_step_ids)

        current.each do |row|
          next unless row.catalog_item_step_id && row.catalog_item_step_option_id
          row.destroy! unless choices.key?(row.catalog_item_step_id)
        end

        choices.each do |step_id, option|
          row = current.find { |existing| existing.catalog_item_step_id == step_id }
          next if row && row.catalog_item_step_option_id == option.id

          attributes = {
            catalog_item_step_id: step_id,
            catalog_item_step_option_id: option.id,
            name: option.catalog_item_step.name,
            value: option.name,
            price: option.price,
            include_in_print: option.catalog_item_step.include_in_print
          }
          row ? row.update!(attributes) : order_item.order_item_steps.create!(attributes)
        end
      end

      # { step_id => option }: a etapa é sempre a da opção escolhida (o id de etapa enviado pelo cliente não é confiável)
      def resolve_step_choices!(catalog_item, steps_data)
        choices = {}
        Array(steps_data).each do |step_data|
          option = CatalogItemStepOption.joins(:catalog_item_step)
                                        .where(catalog_item_steps: { catalog_item_id: catalog_item.id })
                                        .includes(:catalog_item_step)
                                        .find_by(id: step_data[:catalog_item_step_option_id])
          raise "Opção de etapa não encontrada para este item (ela pode ter sido removida do cardápio)" unless option

          step_id = option.catalog_item_step_id
          raise "Escolha apenas uma opção na etapa '#{option.catalog_item_step.name}'" if choices.key?(step_id)

          choices[step_id] = option
        end
        choices
      end

      def validate_required_steps!(catalog_item, chosen_step_ids)
        missing_step = catalog_item.catalog_item_steps.where(required: true).find do |required_step|
          !chosen_step_ids.include?(required_step.id)
        end

        raise "Selecione uma opção para a etapa obrigatória '#{missing_step.name}'" if missing_step.present?
      end

      # Item cujo cardápio foi apagado não tem como ter opções do cardápio: lista vazia não exige nada
      def nothing_to_do?(order_item, wanted)
        wanted.blank? && order_item.catalog_item.nil?
      end

      def catalog_scope!(order_item)
        order_item.catalog_item || raise("O item '#{order_item.name}' não existe mais no cardápio e não pode ter opções alteradas")
      end

      def normalize_ids(ids)
        Array(ids).map(&:to_s).reject(&:blank?).uniq
      end

      def recalculate_order_total
        previous_items_total = order.total_items_price
        total_items_price = order.order_items.reload.sum(&:total_price)
        delivery_fee = Orders::DeliveryFeeRescaler.call(order: order, new_items_total: total_items_price)
        discount = Orders::DiscountRescaler.call(
          order: order, previous_items_total: previous_items_total, new_items_total: total_items_price
        )
        payment_adjustment = order.payment_adjustment_amount || 0
        pickup_adjustment = Orders::PickupAdjustmentRescaler.call(
          order: order, previous_items_total: previous_items_total, new_items_total: total_items_price
        )
        manual_adjustment = order.manual_adjustment || 0
        new_total = [ total_items_price + delivery_fee - discount + payment_adjustment + pickup_adjustment + manual_adjustment, 0 ].max

        order.update(
          total_items_price: total_items_price,
          delivery_fee: delivery_fee,
          discount_amount: discount,
          pickup_adjustment_amount: pickup_adjustment,
          total_price: new_total
        )
      end
    end
  end
end
