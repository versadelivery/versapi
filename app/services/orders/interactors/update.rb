module Orders
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        context.order = update_order
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(message: e.message)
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
            order.customer.update!(customer_updates)
          end
        end

        if params[:address].present?
          address_data = params[:address]
          address_updates = {}
          address_updates[:address] = address_data[:address] if address_data[:address].present?
          address_updates[:number] = address_data[:number] if address_data[:number].present?
          address_updates[:neighborhood] = address_data[:neighborhood] if address_data[:neighborhood].present?
          address_updates[:complement] = address_data[:complement] if address_data[:complement].present?
          address_updates[:reference] = address_data[:reference] if address_data[:reference].present?

          if address_updates.any?
            if order.order_address.present?
              order.order_address.update!(address_updates)
            else
              order.create_order_address!(address_updates)
            end
          end
        end

        if params[:shop].present? && order.shop.present?
          shop_data = params[:shop]
          shop_updates = {}
          shop_updates[:name] = shop_data[:name] if shop_data[:name].present?
          shop_updates[:cellphone] = shop_data[:phone] if shop_data[:phone].present?

          if shop_updates.any?
            order.shop.update!(shop_updates)
          end
        end

        if params[:items].present?
          params[:items].each do |item_id, item_data|
            order_item = order.order_items.find_by(id: item_id)
            if order_item && item_data[:price].present?
              order_item.update!(price: item_data[:price])
            end
          end
        end

        if params[:total].present?
          order.update!(total_price: params[:total])
        elsif order_params[:manual_adjustment].present?
          recalculate_total
        end

        # Adicionar suporte para cancelamento
        if params[:cancellation_reason].present?
          order.update!(cancellation_reason: params[:cancellation_reason])
        end
      end

      def recalculate_total
        total_items_price = order.total_items_price || 0
        delivery_fee = order.delivery_fee || 0
        discount = order.discount_amount || 0
        payment_adjustment = order.payment_adjustment_amount || 0
        pickup_adjustment = order.pickup_adjustment_amount || 0
        manual_adjustment = order.manual_adjustment || 0
        new_total = total_items_price + delivery_fee - discount + payment_adjustment + pickup_adjustment + manual_adjustment

        order.update(total_price: new_total)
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
        has_delivery_person_user_id = p.key?(:delivery_person_user_id) || p.key?("delivery_person_user_id")
        delivery_person_user_id = p[:delivery_person_user_id] || p["delivery_person_user_id"]
        cancellation_reason = p[:cancellation_reason].presence || p["cancellation_reason"].presence
        cancellation_reason_type = p[:cancellation_reason_type].presence || p["cancellation_reason_type"].presence
        payment_method = p[:payment_method].presence || p["payment_method"].presence
        has_manual_adjustment = p.key?(:manual_adjustment) || p.key?("manual_adjustment")
        manual_adjustment = p[:manual_adjustment] || p["manual_adjustment"]
        has_withdrawal = p.key?(:withdrawal) || p.key?("withdrawal")
        withdrawal_value = p[:withdrawal].nil? ? p["withdrawal"] : p[:withdrawal]

        temp_params[:status] = status if status.present?
        temp_params[:paid_at] = paid_flag ? Time.current : nil unless paid_flag.nil?

        if has_delivery_person
          temp_params[:delivery_person] = delivery_person.to_s
          if delivery_person.present? && !has_delivery_person_user_id
            user = order.shop.users.delivery_man.find_by(name: delivery_person.to_s)
            temp_params[:delivery_person_user_id] = user&.id
          end
        end

        if has_delivery_person_user_id
          temp_params[:delivery_person_user_id] = delivery_person_user_id
        end
        temp_params[:cancellation_reason] = cancellation_reason if cancellation_reason.present?
        if cancellation_reason_type.present?
          valid_types = Order.cancellation_reason_types.keys
          temp_params[:cancellation_reason_type] = valid_types.include?(cancellation_reason_type.to_s) ? cancellation_reason_type : "other"
        end
        temp_params[:payment_method] = payment_method if payment_method.present?
        temp_params[:manual_adjustment] = manual_adjustment.to_f if has_manual_adjustment
        temp_params[:withdrawal] = ActiveModel::Type::Boolean.new.cast(withdrawal_value) if has_withdrawal
        temp_params
      end
    end
  end
end
