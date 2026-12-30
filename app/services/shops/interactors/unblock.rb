module Shops
  module Interactors
    # Volta ao estado de antes do bloqueio: aprovada volta aprovada, pendente volta pendente (sem e-mail)
    class Unblock
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        shop.with_lock do
          context.fail!(error: "Esta loja não está bloqueada.") unless shop.blocked?

          shop.update!(blocked_at: nil, blocked_reason: nil, approved: shop.approved_at.present?)
        end

        ActionCable.server.broadcast("shop_status_#{shop.id}", { event: shop.approved? ? "approved" : "disapproved" })
      end
    end
  end
end
