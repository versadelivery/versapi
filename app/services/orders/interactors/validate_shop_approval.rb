module Orders
  module Interactors
    class ValidateShopApproval
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        raise "Loja não encontrada" if shop.blank?
        raise "Esta loja ainda não está disponível para pedidos" unless shop.approved?
        # Pedido agendado pode ser feito com a loja fechada: o horário escolhido é validado em ValidateScheduling
        raise "Esta loja está fechada no momento" if !scheduled? && shop.is_closed?
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def scheduled?
        params.present? && params[:scheduled_for].present?
      end
    end
  end
end
