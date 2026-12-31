module Orders
  module Interactors
    class ValidateShopApproval
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        if shop.blank?
          return context.fail!(error: "Loja não encontrada", error_details: { code: "SHOP_NOT_FOUND" })
        end

        if shop.group&.suspended?
          return context.fail!(error: "Loja temporariamente indisponível.", error_details: { code: "GROUP_SUSPENDED" })
        end

        if shop.blocked?
          return context.fail!(error: "Esta loja não está disponível para pedidos no momento", error_details: { code: "SHOP_BLOCKED" })
        end

        unless shop.approved?
          return context.fail!(error: "Esta loja ainda não está disponível para pedidos", error_details: { code: "SHOP_NOT_APPROVED" })
        end

        if shop.paused?
          return context.fail!(error: "Esta loja está pausada no momento e não está aceitando pedidos", error_details: { code: "SHOP_PAUSED" })
        end

        if shop.draft? || shop.archived?
          return context.fail!(error: "Esta loja ainda não está disponível para pedidos", error_details: { code: "SHOP_UNAVAILABLE" })
        end

        # Pedido agendado pode ser feito com a loja fechada: o horário escolhido é validado em ValidateScheduling
        if !scheduled? && shop.is_closed?
          return context.fail!(error: "Esta loja está fechada no momento")
        end
      end

      private

      def scheduled?
        params.present? && params[:scheduled_for].present?
      end
    end
  end
end
