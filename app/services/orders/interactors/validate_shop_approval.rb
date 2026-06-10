module Orders
  module Interactors
    class ValidateShopApproval
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        raise "Loja não encontrada" if shop.blank?
        raise "Esta loja ainda não está disponível para pedidos" unless shop.approved?
        raise "Esta loja está fechada no momento" if shop.is_closed?
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
