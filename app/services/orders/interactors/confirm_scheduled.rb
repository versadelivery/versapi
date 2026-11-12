module Orders
  module Interactors
    # O lojista aceita o pedido agendado: fica confirmado e continua aguardando o horário (liberação automática).
    class ConfirmScheduled
      include Interactor
      include SentryCapturable

      delegate :order, to: :context

      def call
        order.with_lock do
          context.fail!(error: "Este pedido não está aguardando aceite") unless order.scheduled_pending?
          order.update!(scheduled_confirmed_at: order.scheduled_confirmed_at || Time.current)
        end
      rescue Interactor::Failure
        raise
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
