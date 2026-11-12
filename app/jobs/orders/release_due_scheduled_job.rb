module Orders
  # Rede de segurança (todo minuto): libera o que passou do horário caso o job exato tenha se perdido
  # (Redis reiniciado, deploy, fila parada).
  class ReleaseDueScheduledJob < ApplicationJob
    queue_as :default

    def perform
      Order.scheduled_due.find_each do |order|
        Orders::ReleaseScheduledJob.perform_now(order.id)
      rescue StandardError => e
        Rails.logger.error("[Orders] Falha ao liberar pedido agendado #{order.id}: #{e.message}")
      end
    end
  end
end
