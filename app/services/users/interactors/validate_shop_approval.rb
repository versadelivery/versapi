module Users
  module Interactors
    class ValidateShopApproval
      include Interactor
      include SentryCapturable

      delegate :user, to: :context

      def call
        raise "Usuário não encontrado" if user.blank?

        shops = user.accessible_shops.to_a
        shops = [ user.shop ].compact if shops.empty?

        raise "Sua loja ainda não foi aprovada. Aguarde a aprovação do administrador." if shops.empty?

        # Se ao menos uma loja acessível estiver aprovada e não bloqueada, o login é permitido
        return if shops.any? { |shop| shop.approved? && !shop.blocked? }

        if shops.all?(&:blocked?)
          context.fail!(error: "Sua loja está bloqueada. Fale com o suporte da Versa.")
        else
          raise "Sua loja ainda não foi aprovada. Aguarde a aprovação do administrador."
        end
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
