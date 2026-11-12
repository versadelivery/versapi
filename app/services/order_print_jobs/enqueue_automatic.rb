module OrderPrintJobs
  class EnqueueAutomatic
    def self.call(order, trigger: "received")
      # Pedido agendado só imprime quando é liberado (Orders::Interactors::ReleaseScheduled)
      return if order.scheduled_pending?

      config = order.shop.shop_printer_config
      return unless config

      %w[summary complete].each do |mode|
        next unless config.public_send("#{mode}_enabled")
        next unless config.public_send("#{mode}_automation") == "automatic"
        next unless config.public_send("#{mode}_trigger") == trigger.to_s

        PrintJob.find_or_create_by!(order: order, receipt_mode: mode, source: "automatic") do |job|
          job.shop = order.shop
          job.font_size = config.public_send("#{mode}_font_size")
        end
      end
    rescue StandardError => error
      Rails.logger.error("Falha ao enfileirar impressão automática do pedido #{order.id}: #{error.message}")
      Sentry.capture_exception(error) if defined?(Sentry)
      nil
    end
  end
end
