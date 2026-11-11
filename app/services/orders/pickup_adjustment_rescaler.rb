module Orders
  # Desconto ou acréscimo de retirada em porcentagem acompanha os itens: quando o lojista muda pesos ou itens
  # depois do pedido, o valor em R$ é refeito com a mesma taxa que o pedido já tinha. Valor fixo não muda.
  class PickupAdjustmentRescaler
    def self.call(order:, previous_items_total:, new_items_total:)
      current = order.pickup_adjustment_amount.to_f
      config = order.shop.shop_delivery_config

      return current unless order.withdrawal? && current != 0
      return current unless config&.pickup_value_percentage? && !config.pickup_adjustment_none?
      return current unless previous_items_total.to_f.positive?

      (current * new_items_total.to_f / previous_items_total.to_f).round(2)
    end
  end
end
