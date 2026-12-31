module Orders
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        validate_delivery_person!
        release_scheduled_before_status_change
        context.order = update_order
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(message: e.message)
      end

      private

      def validate_delivery_person!
        p = params || {}
        raw_id = p[:delivery_person_user_id] || p["delivery_person_user_id"]
        return if raw_id.blank?

        deliverer = User.find_by(id: raw_id)
        return if deliverer&.deliverer_for?(order.shop)

        context.fail!(
          message: "Entregador não está vinculado a esta loja.",
          code: "DELIVERY_PERSON_NOT_IN_SHOP"
        )
      end

      # Clientes antigos movem o pedido agendado pelo status (botão Aceitar): isso libera o pedido como o botão novo
      def release_scheduled_before_status_change
        return unless order.scheduled_pending?

        status = order_params[:status]
        return if status.blank? || status.to_s == "cancelled"

        result = Orders::Interactors::ReleaseScheduled.call(order: order)
        context.fail!(message: result.error) if result.failure?
        order.reload
      end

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

        # Preço e total nunca vêm do cliente: o servidor calcula a partir do cardápio e do pagamento

        # Adicionar suporte para cancelamento
        if params[:cancellation_reason].present?
          order.update!(cancellation_reason: params[:cancellation_reason])
        end
      end

      def order_params
        temp_params = {}
        p = params || {}
        status = p[:status].presence || p["status"].presence
        paid_flag = if p.key?(:paid_at)
          ActiveModel::Type::Boolean.new.cast(p[:paid_at])
        elsif p.key?("paid_at")
          ActiveModel::Type::Boolean.new.cast(p["paid_at"])
        end
        has_delivery_person = p.key?(:delivery_person) || p.key?("delivery_person")
        delivery_person = p[:delivery_person] || p["delivery_person"]
        has_delivery_person_user_id = p.key?(:delivery_person_user_id) || p.key?("delivery_person_user_id")
        delivery_person_user_id = p[:delivery_person_user_id] || p["delivery_person_user_id"]
        cancellation_reason = p[:cancellation_reason].presence || p["cancellation_reason"].presence
        cancellation_reason_type = p[:cancellation_reason_type].presence || p["cancellation_reason_type"].presence
        has_withdrawal = p.key?(:withdrawal) || p.key?("withdrawal")
        withdrawal_value = p[:withdrawal].nil? ? p["withdrawal"] : p[:withdrawal]

        temp_params[:status] = status if status.present?
        temp_params[:paid_at] = paid_flag ? Time.current : nil unless paid_flag.nil?

        if has_delivery_person
          temp_params[:delivery_person] = delivery_person.to_s
          if delivery_person.present? && !has_delivery_person_user_id
            user = order.shop.deliverers.find_by(name: delivery_person.to_s)
            temp_params[:delivery_person_user_id] = user&.id
          end
        end

        if has_delivery_person_user_id
          temp_params[:delivery_person_user_id] = delivery_person_user_id
        end
        temp_params[:cancellation_reason] = cancellation_reason if cancellation_reason.present?
        if cancellation_reason_type.present?
          valid_types = Order.cancellation_reason_types.keys
          type_key = cancellation_reason_type.to_s
          # O canal do admin manda o motivo como número (valor do enum): converte para a chave
          type_key = Order.cancellation_reason_types.key(type_key.to_i).to_s if type_key.match?(/\A\d+\z/)
          temp_params[:cancellation_reason_type] = valid_types.include?(type_key) ? type_key : "other"
        end
        if p.key?(:observation) || p.key?("observation")
          temp_params[:observation] = order.without_delivery_observation(p[:observation] || p["observation"])
        end
        if (p.key?(:delivery_observation) || p.key?("delivery_observation")) && !order.withdrawal?
          temp_params[:delivery_observation] = (p[:delivery_observation] || p["delivery_observation"]).presence
        end
        temp_params[:withdrawal] = ActiveModel::Type::Boolean.new.cast(withdrawal_value) if has_withdrawal
        temp_params
      end
    end
  end
end
