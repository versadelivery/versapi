module Coupons
  module Interactors
    class Validate
      include Interactor
      include SentryCapturable

      delegate :code, :shop_id, to: :context

      def call
        context.fail!(error: "Código do cupom é obrigatório") if code.blank?
        context.fail!(error: "Loja é obrigatória") if shop_id.blank?

        coupon = Coupon.find_by(code: code.upcase.strip, shop_id: shop_id)
        context.fail!(error: "Cupom não encontrado") unless coupon

        unless coupon.active?
          context.fail!(error: "Cupom inativo")
        end

        if coupon.not_started?
          context.fail!(error: "Cupom ainda não está válido")
        end

        if coupon.expired?
          context.fail!(error: "Cupom expirado")
        end

        if coupon.exhausted?
          context.fail!(error: "Cupom esgotado")
        end

        context.coupon = coupon
      end
    end
  end
end
