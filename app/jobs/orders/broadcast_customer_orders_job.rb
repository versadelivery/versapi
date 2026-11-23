module Orders
  # Lista inteira de pedidos do cliente (contrato antigo do site/app do cliente: `orders_updated`).
  # Serializar o histórico inteiro a cada alteração fazia salvar/criar um pedido ficar mais lento a cada pedido
  # do cliente (um pedido sofre ~16 alterações só para ser criado). Agora sai fora da requisição e no máximo uma
  # vez a cada DEBOUNCE por cliente: várias alterações seguidas viram uma mensagem só, já com tudo gravado.
  class BroadcastCustomerOrdersJob < ApplicationJob
    queue_as :default

    DEBOUNCE = 2.seconds

    def self.enqueue_debounced(customer_id)
      return unless Rails.cache.write("customer_orders_broadcast:#{customer_id}", 1, unless_exist: true, expires_in: DEBOUNCE + 3.seconds)

      set(wait: DEBOUNCE).perform_later(customer_id)
    end

    def perform(customer_id)
      Rails.cache.delete("customer_orders_broadcast:#{customer_id}")

      ActionCable.server.broadcast("customer_orders_#{customer_id}", {
        event: "orders_updated",
        data: OrderSerializer.new(Order.where(customer_id: customer_id).order(created_at: :desc).with_broadcast_includes)
      })
    end
  end
end
