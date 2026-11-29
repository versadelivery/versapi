module Orders
  # Frete grátis acima de um valor: quando os itens mudam depois do pedido, a taxa acompanha a regra do
  # cadastro (passou do mínimo = grátis, caiu abaixo = volta a cobrar). Só para taxa por bairro ou fixa;
  # por km (trajeto já gravado) e pagamento dividido (partes já fechadas) mantêm a taxa atual.
  class DeliveryFeeRescaler
    def self.call(order:, new_items_total:)
      current = order.delivery_fee.to_d
      return current if order.withdrawal? || order.order_payments.any?

      config = order.shop.shop_delivery_config
      amount, threshold =
        case config&.delivery_fee_kind
        when "fixed" then [ config.amount, config.min_value_free_delivery ]
        when "per_neighborhood"
          hood = order.order_address&.shop_delivery_neighborhood
          return current if hood.blank?

          [ hood.amount, hood.min_value_free_delivery ]
        else return current
        end
      return current if amount.blank?

      threshold.present? && threshold.to_d.positive? && new_items_total.to_d >= threshold.to_d ? 0.to_d : amount.to_d
    end
  end
end
