module TableSessions
  module Interactors
    class Close
      include Interactor

      delegate :shop, :table_session, :params, :user, to: :context

      def call
        validate_ownership
        validate_status

        table_session.update!(
          status: :closed,
          closed_by: user,
          closed_at: Time.current,
          total_amount: params[:total_amount] || 0,
          notes: params[:notes] || table_session.notes
        )
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def validate_ownership
        return if table_session.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def validate_status
        return if table_session.open?
        context.fail!(error: "Comanda já está fechada")
      end
    end
  end
end
