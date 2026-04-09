module Orders
  module Interactors
    class Create
      include Interactor

      delegate :customer, :shop, :params, :created_by_user_id, to: :context

      def call
        context.fail!(error: "Cliente bloqueado") if customer&.blocked?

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
          status: shop.auto_accept_orders? ? :accepted : :received,
          withdrawal: params[:withdrawal],
          payment_method: params[:payment_method],
          customer_name: params[:customer_name],
          customer_phone: params[:customer_phone],
          table_session_id: params[:table_session_id],
          created_by_user_id: created_by_user_id
        )
      end
    end
  end
end
