module Orders
  module Interactors
    class ApplyCoupon
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        coupon_code = params[:coupon_code]
        return if coupon_code.blank?

        coupon = find_coupon(coupon_code)

        coupon.with_lock do
          validate_coupon!(coupon)
          validate_minimum_order!(coupon)

          discount = calculate_discount(coupon)
          order.update!(coupon: coupon, discount_amount: discount)
          coupon.increment!(:usage_count)
        end
      end

      private

      def find_coupon(code)
        coupon = Coupon.find_by(code: code.upcase.strip, shop_id: order.shop_id)
        context.fail!(error: "Cupom não encontrado") unless coupon
        coupon
      end

      def validate_coupon!(coupon)
        context.fail!(error: "Cupom inativo") unless coupon.active?
        context.fail!(error: "Cupom ainda não está válido") if coupon.not_started?
        context.fail!(error: "Cupom expirado") if coupon.expired?
        context.fail!(error: "Cupom esgotado") if coupon.exhausted?
      end

      def validate_minimum_order!(coupon)
        return if coupon.minimum_order_value.blank? || coupon.minimum_order_value <= 0

        if order.total_items_price < coupon.minimum_order_value
          context.fail!(error: "Valor mínimo do pedido para este cupom é R$ #{coupon.minimum_order_value.to_f.round(2)}")
        end
      end

      def calculate_discount(coupon)
        if coupon.fixed_value?
          [ coupon.value, order.total_items_price ].min
        else
          (order.total_items_price * (coupon.value / 100.0)).round(2)
        end
      end
    end
  end
end
