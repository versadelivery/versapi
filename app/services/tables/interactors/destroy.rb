module Tables
  module Interactors
    class Destroy
      include Interactor
      include SentryCapturable

      delegate :shop, :table, to: :context

      def call
        validate_ownership
        validate_no_open_session
        validate_no_order_history
        table.destroy!
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_ownership
        return if table.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def validate_no_open_session
        return unless table.occupied?
        context.fail!(error: "A mesa tem uma comanda aberta. Feche a comanda antes de excluir a mesa.")
      end

      def validate_no_order_history
        return unless table.table_sessions.joins(:orders).exists?
        context.fail!(error: "A mesa tem pedidos no histórico e não pode ser excluída. Desative a mesa para tirá-la de uso.")
      end
    end
  end
end
