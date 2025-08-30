module Orders
  module Interactors
    class EditItems
      include Interactor

      delegate :order, :params, to: :context

      def call
        return context.fail!(message: "Pedido não encontrado") unless order
        return context.fail!(message: "Parâmetros inválidos") unless params[:items].present?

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
            order_item.update(quantity: item_data[:quantity])
          end

          # Atualizar preço
          if item_data[:price].present?
            order_item.update(price: item_data[:price])
          end

          # Atualizar observação
          if item_data[:observation].present?
            order_item.update(observation: item_data[:observation])
          end

          # Atualizar extras
          if item_data[:extras_ids].present?
            order_item.update(extras_ids: item_data[:extras_ids])
          end

          # Atualizar métodos de preparo
          if item_data[:prepare_methods_ids].present?
            order_item.update(prepare_methods_ids: item_data[:prepare_methods_ids])
          end

          # Atualizar passos
          if item_data[:steps].present?
            update_item_steps(order_item, item_data[:steps])
          end
        end
      end

      def update_item_steps(order_item, steps_data)
        # Remover passos existentes
        order_item.order_item_steps.destroy_all

        # Criar novos passos
        steps_data.each do |step_data|
          order_item.order_item_steps.create!(
            catalog_item_step_id: step_data[:catalog_item_step_id],
            catalog_item_step_option_id: step_data[:catalog_item_step_option_id]
          )
        end
      end

      def recalculate_order_total
        total_items_price = order.order_items.sum(&:total_price)
        delivery_fee = order.delivery_fee || 0
        new_total = total_items_price + delivery_fee
        
        order.update(
          total_items_price: total_items_price,
          total_price: new_total
        )
      end
    end
  end
end

