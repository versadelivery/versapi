module Orders
  module Interactors
    # Venda de balcão/retirada feita pela equipe: o atendente já pode deixar o pedido entregue e/ou pago na criação.
    # Entregue pula o fluxo de status (a venda já aconteceu) e só marca pago se o atendente pediu.
    class ApplyInitialState
      include Interactor
      include SentryCapturable

      delegate :order, :params, :created_by_user_id, to: :context

      def call
        return if created_by_user_id.blank? || !order.withdrawal? || order.table_session_id.present?

        delivered = flag(:delivered)
        paid = flag(:paid)
        return unless delivered || paid

        order.skip_status_flow = true
        order.skip_auto_paid = true
        attrs = {}
        attrs[:status] = :delivered if delivered
        attrs[:paid_at] = Time.current if paid
        order.update!(attrs)
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def flag(key)
        ActiveModel::Type::Boolean.new.cast(params[key]) == true
      end
    end
  end
end
