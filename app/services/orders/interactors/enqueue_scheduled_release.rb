module Orders
  module Interactors
    # Último passo da criação: agenda a liberação automática do pedido para o horário combinado.
    # Fica no fim da cadeia para não agendar nada de um pedido que falhou no meio.
    class EnqueueScheduledRelease
      include Interactor

      delegate :order, to: :context

      def call
        return unless order&.scheduled_for

        job = Orders::ReleaseScheduledJob.set(wait_until: order.scheduled_for).perform_later(order.id)
        order.update_column(:scheduled_job_id, job.provider_job_id)
      end
    end
  end
end
