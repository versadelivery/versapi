module Fiscal
  class IssueFiscalNoteJob < ApplicationJob
    queue_as :fiscal

    def perform(order_id)
      order = Order.find(order_id)
      Fiscal::Interactors::IssueFiscalNote.call(order: order)
    rescue ActiveRecord::RecordNotFound => e
      Rails.logger.error("[Fiscal] Pedido #{order_id} não encontrado: #{e.message}")
    end
  end
end
