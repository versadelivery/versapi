module Users
  module Interactors
    class ValidateShopApproval
      include Interactor

      delegate :user, to: :context

      def call
        raise "User not found" if user.blank?
        raise "Sua loja ainda não foi aprovada. Aguarde a aprovação do administrador." unless user.shop&.approved?
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
