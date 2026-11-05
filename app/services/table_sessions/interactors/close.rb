module TableSessions
  module Interactors
    class Close
      include Interactor
      include SentryCapturable

      delegate :shop, :table_session, :params, :user, to: :context

      def call
        validate_ownership

        table_session.with_lock do
          validate_status

          subtotal = if params[:total_amount].present? && params[:total_amount].to_f > 0
                       params[:total_amount].to_f
          else
                       table_session.orders_total.to_f
          end

          fee_amount = calculate_service_fee(subtotal)

          table_session.update!(
            status: :closed,
            closed_by: user,
            closed_at: Time.current,
            total_amount: subtotal + fee_amount,
            service_fee_amount: fee_amount,
            notes: params[:notes] || table_session.notes
          )
        end
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def calculate_service_fee(subtotal)
        config = shop.shop_payment_config
        return 0 unless config&.service_fee_enabled?

        (subtotal * config.service_fee_percentage / 100).round(2)
      end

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
