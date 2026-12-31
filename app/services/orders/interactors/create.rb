module Orders
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :customer, :shop, :params, :created_by_user_id, to: :context

      def call
        context.fail!(error: "Cliente bloqueado") if customer&.blocked?
        if customer.present? && customer.group_id != shop.group_id
          context.fail!(error: "Cliente não pertence a este estabelecimento")
        end

        validate_table_session if params[:table_session_id].present?

        context.order = create_order
      end

      private

      def validate_table_session
        session = TableSession.find_by(id: params[:table_session_id])
        context.fail!(error: "Comanda não encontrada") unless session
        context.fail!(error: "Comanda não pertence a esta loja") unless session.shop_id == shop.id
        context.fail!(error: "Comanda não está aberta") unless session.open?
      end

      def create_order
        Order.create!(
          customer: customer,
          shop: shop,
          group: shop.group,
          # Pedido agendado sempre começa aguardando aceite; o aceite automático vale na liberação
          status: shop.auto_accept_orders? && context.scheduled_for.nil? ? :accepted : :received,
          scheduled_for: context.scheduled_for,
          withdrawal: params[:withdrawal],
          payment_method: primary_payment_method,
          manual_pix_payment_moment: manual_pix_moment,
          customer_name: params[:customer_name],
          customer_phone: params[:customer_phone],
          table_session_id: params[:table_session_id],
          observation: params[:observation].presence,
          delivery_observation: delivery_observation,
          created_by_user_id: created_by_user_id
        )
      end

      # Só existe em pedido que sai para entrega: retirada, balcão e mesa ignoram o que vier
      def delivery_observation
        return nil if params[:table_session_id].present? || ActiveModel::Type::Boolean.new.cast(params[:withdrawal])

        params[:delivery_observation].presence
      end

      # Pagamento dividido: a forma principal do pedido é a primeira; as partes ficam em order_payments
      def primary_payment_method
        context.payments&.first&.dig(:payment_method) || params[:payment_method]
      end

      def manual_pix_moment
        uses_manual_pix = primary_payment_method.to_s == "manual_pix" ||
                          context.payments&.any? { |p| p[:payment_method].to_s == "manual_pix" }
        return nil unless uses_manual_pix

        shop.shop_payment_config&.manual_pix_payment_moment
      end
    end
  end
end
