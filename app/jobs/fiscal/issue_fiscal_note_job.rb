module Fiscal
  class IssueFiscalNoteJob < ApplicationJob
    queue_as :fiscal
    sidekiq_options retry: 5

    def perform(order_id)
      order = Order.find(order_id)
      result = Fiscal::Interactors::IssueFiscalNote.call(order: order)
      return if result.success?

      Rails.logger.warn("[Fiscal] Falha ao emitir NF-e (pedido #{order_id}): #{result.error}")
    rescue ActiveRecord::RecordNotFound => e
      Rails.logger.error("[Fiscal] Pedido #{order_id} não encontrado: #{e.message}")
    end
  end
end
