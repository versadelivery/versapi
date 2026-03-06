module Orders
  module Interactors
    class Update
      include Interactor

      delegate :order, :params, to: :context

      def call
        context.order = update_order
      end

      private

      def update_order
        if order.update(order_params)
          update_related_data if params.present?
          order.reload
        else
          context.fail!(message: order.errors.full_messages.join(", "))
        end
      end

      def update_related_data
        if params[:customer].present? && order.customer.present?
          customer_data = params[:customer]
          customer_updates = {}
          customer_updates[:name] = customer_data[:name] if customer_data[:name].present?
          customer_updates[:cellphone] = customer_data[:phone] if customer_data[:phone].present?

          if customer_updates.any?
            order.customer.update(customer_updates)
          end
        end

        if params[:address].present? && order.order_address.present?
          address_data = params[:address]
          address_updates = {}
          address_updates[:address] = address_data[:address] if address_data[:address].present?
          address_updates[:neighborhood] = address_data[:neighborhood] if address_data[:neighborhood].present?
          address_updates[:complement] = address_data[:complement] if address_data[:complement].present?
          address_updates[:reference] = address_data[:reference] if address_data[:reference].present?

          if address_updates.any?
            order.order_address.update(address_updates)
          end
        end

        if params[:shop].present? && order.shop.present?
          shop_data = params[:shop]
          shop_updates = {}
          shop_updates[:name] = shop_data[:name] if shop_data[:name].present?
          shop_updates[:cellphone] = shop_data[:phone] if shop_data[:phone].present?

          if shop_updates.any?
            order.shop.update(shop_updates)
          end
        end

        if params[:items].present?
          params[:items].each do |item_id, item_data|
            order_item = order.order_items.find_by(id: item_id)
            if order_item && item_data[:price].present?
              order_item.update(price: item_data[:price])
            end
          end
        end

        if params[:total].present?
          order.update(total_price: params[:total])
        end

        # Adicionar suporte para cancelamento
        if params[:cancellation_reason].present?
          order.update(cancellation_reason: params[:cancellation_reason])
        end
      end

      def order_params
        temp_params = {}
        p = params || {}
        status = p[:status].presence || p["status"].presence
        paid_flag = if p.key?(:paid_at) || p.key?("paid_at")
          ActiveModel::Type::Boolean.new.cast(p[:paid_at] || p["paid_at"])
        else
          nil
        end
        has_delivery_person = p.key?(:delivery_person) || p.key?("delivery_person")
        delivery_person = p[:delivery_person] || p["delivery_person"]
        cancellation_reason = p[:cancellation_reason].presence || p["cancellation_reason"].presence
        cancellation_reason_type = p[:cancellation_reason_type].presence || p["cancellation_reason_type"].presence

        temp_params[:status] = status if status.present?
        temp_params[:paid_at] = Time.now if paid_flag == true
        temp_params[:delivery_person] = delivery_person.to_s if has_delivery_person
        temp_params[:cancellation_reason] = cancellation_reason if cancellation_reason.present?
        temp_params[:cancellation_reason_type] = cancellation_reason_type if cancellation_reason_type.present?
        temp_params
      end
    end
  end
end
