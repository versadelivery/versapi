module Orders
  # Cupom acompanha os itens quando o pedido é editado: percentual mantém a mesma taxa do pedido e fixo nunca passa
  # do total dos itens (senao o desconto sobra e o total vira negativo).
  class DiscountRescaler
    def self.call(order:, previous_items_total:, new_items_total:)
      current = order.discount_amount.to_d
      coupon = order.coupon
      return current if coupon.blank? || current.zero?

      if coupon.percentage?
        return current unless previous_items_total.to_d.positive?

        (current * new_items_total.to_d / previous_items_total.to_d).round(2)
      else
        [ coupon.value.to_d, new_items_total.to_d ].min
      end
    end
  end
end
