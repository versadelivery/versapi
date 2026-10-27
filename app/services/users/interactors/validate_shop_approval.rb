module Users
  module Interactors
    class ValidateShopApproval
      include Interactor
      include SentryCapturable

      delegate :user, to: :context

      def call
        raise "Usuário não encontrado" if user.blank?
        raise "Sua loja ainda não foi aprovada. Aguarde a aprovação do administrador." unless user.shop&.approved?
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
