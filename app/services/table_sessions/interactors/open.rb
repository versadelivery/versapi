module TableSessions
  module Interactors
    class Open
      include Interactor
      include SentryCapturable

      delegate :shop, :params, :user, to: :context

      def call
        table = shop.tables.find(params[:table_id])

        # trava a linha da mesa: a checagem de "ocupada" e a criação viram uma operação só
        table.with_lock do
          unless table.active?
            context.fail!(error: "Mesa inativa")
          end

          if table.occupied?
            context.fail!(error: "Mesa já está ocupada")
          end

          context.table_session = shop.table_sessions.create!(
            table: table,
            opened_by: user,
            opened_at: Time.current,
            customer_name: params[:customer_name],
            customer_count: params[:customer_count] || 1,
            notes: params[:notes]
          )
        end
      rescue ActiveRecord::RecordNotFound
        context.fail!(error: "Mesa não encontrada")
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
