module Orders
  # Compatibilidade com clientes antigos do painel (apps instalados e abas de web abertas antes da mudança):
  # eles só entendem `order_updated` com a lista inteira dos pedidos do dia. Os clientes novos recebem só o pedido
  # que mudou (`order_upserted`, stream order_admin_v2_*) e nem escutam este stream.
  #
  # A lista inteira é cara (centenas de consultas e centenas de KB), então sai fora da requisição que salvou o
  # pedido e no máximo uma vez a cada DEBOUNCE por loja: várias alterações seguidas viram uma mensagem só.
  #
  # Remover quando as versões antigas do app e da web saírem de circulação.
  class BroadcastLegacyAdminJob < ApplicationJob
    queue_as :default

    DEBOUNCE = 2.seconds

    def self.stream_for(shop_id)
      "order_admin_#{shop_id}"
    end

    def self.enqueue_debounced(shop_id)
      # write com unless_exist é atômico no cache em Redis: só o primeiro aviso da janela agenda o envio
      return unless Rails.cache.write("legacy_admin_broadcast:#{shop_id}", 1, unless_exist: true, expires_in: DEBOUNCE + 3.seconds)

      set(wait: DEBOUNCE).perform_later(shop_id)
    end

    def perform(shop_id)
      Rails.cache.delete("legacy_admin_broadcast:#{shop_id}")

      ActionCable.server.broadcast(self.class.stream_for(shop_id), {
        event: "order_updated",
        data: OrderSerializer.board(Order.where(shop_id: shop_id).operational.with_broadcast_includes)
      })
    end
  end
end
