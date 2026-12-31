module Shops
  module Interactors
    # Bloqueio total: `approved: false` fecha os portões que já existem; `approved_at` guarda como a loja estava
    class Block
      include Interactor
      include SentryCapturable

      REASON_LIMIT = 300

      delegate :shop, to: :context

      def call
        reason = context.reason.to_s.strip
        context.fail!(error: "Informe o motivo do bloqueio.") if reason.blank?
        context.fail!(error: "O motivo deve ter até #{REASON_LIMIT} caracteres.") if reason.length > REASON_LIMIT

        shop.with_lock do
          context.fail!(error: "Esta loja já está bloqueada.") if shop.blocked?

          shop.update!(
            blocked_at: Time.current,
            blocked_reason: reason,
            approved_at: shop.approved? ? (shop.approved_at || Time.current) : nil,
            approved: false
          )
        end

        notify_and_disconnect
      end

      private

      # Assinatura já feita continua recebendo pedido: derruba os sockets (a reassinatura é recusada)
      def notify_and_disconnect
        ActionCable.server.broadcast("shop_status_#{shop.id}", { event: "blocked" })
        shop.accessible_users.find_each { |user| ActionCable.server.remote_connections.where(current_actor: user).disconnect }
      end
    end
  end
end
