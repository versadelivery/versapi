module Shops
  module Interactors
    # Indicador incluído depois do cadastro. Não cria nem recalcula comissão: vale a partir de `referred_at`
    class AssignReferrer
      include Interactor
      include SentryCapturable

      delegate :shop, :referrer_shop_id, to: :context

      def call
        shop.with_lock do
          context.fail!(error: "Esta loja já tem indicador.") if shop.referred_by_shop_id.present?

          referrer = Shop.find_by(id: referrer_shop_id)
          context.fail!(error: "Escolha uma loja aprovada como indicadora.") unless referrer&.approved?
          context.fail!(error: "A loja não pode indicar a si mesma.") if referrer.id == shop.id
          context.fail!(error: "Esta loja foi indicada por ela: a indicação não pode ser cruzada.") if referrer.referred_by_shop_id == shop.id

          shop.update!(referred_by_shop: referrer, referred_at: Time.current)
        end
      end
    end
  end
end
