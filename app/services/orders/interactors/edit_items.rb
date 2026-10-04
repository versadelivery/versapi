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
          ActiveRecord::Base.transaction do
            update_order_items
            recalculate_order_total
            order.reload
          end
        rescue => e
          context.fail!(message: "Erro ao editar itens: #{e.message}")
        end
      end

      private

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
            update_item_weight(order_item, item_data[:weight])
          end

          # Atualizar preço
          if item_data[:price].present?
            order_item.update!(price: item_data[:price])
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

          # Peso, extras, passos e preço mudam o valor do item
          OrderItems::Interactors::CalculateTotal.call!(order_item: order_item.reload)
        end
      end

      def update_item_weight(order_item, weight)
        unless order_item.weight_per_kg? || order_item.weight_per_g?
          raise "O item '#{order_item.name}' não é vendido por peso"
        end
        raise "O peso deve ser maior que zero" unless weight.to_d.positive?

        order_item.update!(weight: weight)
      end

      def update_item_extras(order_item, extras_ids)
        order_item.order_item_extras.destroy_all
        return if extras_ids.blank?

        extras_ids.each do |extra_id|
          catalog_extra = CatalogItemExtra.find_by(id: extra_id)
          next unless catalog_extra

          order_item.order_item_extras.create!(
            catalog_item_extra: catalog_extra,
            name: catalog_extra.name,
            price: catalog_extra.price
          )
        end
      end

      def update_item_prepare_methods(order_item, method_ids)
        method_ids = Array(method_ids).map(&:to_s)
        catalog_item = order_item.catalog_item
        if catalog_item.prepare_methods_limit.present? && method_ids.uniq.length != method_ids.length
          raise "Selecione cada modo de preparo apenas uma vez"
        end
        if catalog_item.prepare_methods_limit.present? && method_ids.length > catalog_item.prepare_methods_limit
          raise "Este item permite selecionar no máximo #{catalog_item.prepare_methods_limit} modo(s) de preparo"
        end

        order_item.order_item_prepare_methods.destroy_all
        return if method_ids.blank?

        method_ids.each do |method_id|
          catalog_method = CatalogItemPrepareMethod.find_by(id: method_id, catalog_item_id: catalog_item.id)
          next unless catalog_method

          order_item.order_item_prepare_methods.create!(
            catalog_item_prepare_method: catalog_method,
            name: catalog_method.name
          )
        end
      end

      def update_item_steps(order_item, steps_data)
        validate_required_steps!(order_item.catalog_item, steps_data)

        # Remover passos existentes
        order_item.order_item_steps.destroy_all

        # Criar novos passos
        Array(steps_data).each do |step_data|
          catalog_item_step_option = CatalogItemStepOption.find_by(id: step_data[:catalog_item_step_option_id])
          next unless catalog_item_step_option

          order_item.order_item_steps.create!(
            catalog_item_step_id: step_data[:catalog_item_step_id],
            catalog_item_step_option_id: step_data[:catalog_item_step_option_id],
            name: catalog_item_step_option.catalog_item_step.name,
            value: catalog_item_step_option.name,
            price: catalog_item_step_option.price
          )
        end
      end

      def validate_required_steps!(catalog_item, steps_data)
        provided_step_ids = Array(steps_data).map { |step| step[:catalog_item_step_id].to_s }

        missing_step = catalog_item.catalog_item_steps.where(required: true).find do |required_step|
          !provided_step_ids.include?(required_step.id.to_s)
        end

        raise "Selecione uma opção para a etapa obrigatória '#{missing_step.name}'" if missing_step.present?
      end

      def recalculate_order_total
        total_items_price = order.order_items.sum(&:total_price)
        delivery_fee = order.delivery_fee || 0
        discount = order.discount_amount || 0
        payment_adjustment = order.payment_adjustment_amount || 0
        pickup_adjustment = order.pickup_adjustment_amount || 0
        manual_adjustment = order.manual_adjustment || 0
        new_total = total_items_price + delivery_fee - discount + payment_adjustment + pickup_adjustment + manual_adjustment

        order.update(
          total_items_price: total_items_price,
          total_price: new_total
        )
      end
    end
  end
end
