module TableSessions
  module Interactors
    class List
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        sessions = shop.table_sessions.includes(:table, :opened_by, :closed_by)

        sessions = filter_by_status(sessions)
        sessions = filter_by_table(sessions)
        sessions = filter_by_date(sessions)

        context.table_sessions = sessions.order(opened_at: :desc)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def filter_by_status(sessions)
        return sessions unless params[:status].present?
        sessions.where(status: params[:status])
      end

      def filter_by_table(sessions)
        return sessions unless params[:table_id].present?
        sessions.where(table_id: params[:table_id])
      end

      def filter_by_date(sessions)
        if params[:start_date].present?
          sessions = sessions.where("opened_at >= ?", params[:start_date].to_date.beginning_of_day)
        end
        if params[:end_date].present?
          sessions = sessions.where("opened_at <= ?", params[:end_date].to_date.end_of_day)
        end
        sessions
      end
    end
  end
end
