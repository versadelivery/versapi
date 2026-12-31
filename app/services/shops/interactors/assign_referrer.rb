module Shops
  module Interactors
    # Indicador incluído depois do cadastro. Não cria nem recalcula comissão: vale a partir de `referred_at`
    class AssignReferrer
      include Interactor
      include SentryCapturable

      delegate :shop, :referrer_shop_id, to: :context

      def call
        group = shop.group
        group.with_lock do
          context.fail!(error: "Esta loja já tem indicador.") if group.referred_by_group_id.present?

          referrer = Shop.find_by(id: referrer_shop_id)
          referrer_group = referrer&.group
          context.fail!(error: "Escolha uma loja aprovada como indicadora.") unless referrer&.approved? && referrer_group
          context.fail!(error: "A loja não pode indicar a si mesma.") if referrer_group.id == group.id
          context.fail!(error: "Esta loja foi indicada por ela: a indicação não pode ser cruzada.") if referrer_group.referred_by_group_id == group.id

          now = Time.current
          group.update!(referred_by_group: referrer_group, referred_at: now)
          shop.update_columns(referred_by_shop_id: referrer.id, referred_at: now)
        end
      end
    end
  end
end
