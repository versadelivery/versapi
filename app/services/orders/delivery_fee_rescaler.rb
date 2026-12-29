module Orders
  # Frete grátis (por item ou acima de um valor): quando os itens mudam depois do pedido,
  # a taxa acompanha a regra atual do cadastro. Pedidos de retirada ou com pagamento dividido
  # (partes já fechadas) mantêm a taxa atual.
  class DeliveryFeeRescaler
    def self.call(order:, new_items_total:)
      current = order.delivery_fee.to_d
      return current if order.withdrawal? || order.order_payments.any?

      config = order.shop.shop_delivery_config
      return current if config.blank? || config.to_be_agreed?

      amount, threshold, eval_opts = resolve_fee_context(order, config)
      return current if amount.blank?

      catalog_items = order.order_items
                           .includes(catalog_item: :free_delivery_neighborhoods)
                           .filter_map(&:catalog_item)

      free_by_item = DeliveryFees::ItemFreeDeliveryEvaluator.call(
        catalog_items: catalog_items,
        shop_delivery_config: config,
        **eval_opts
      ).qualified?

      free_by_threshold = threshold.present? && threshold.to_d.positive? && new_items_total.to_d.round(2) >= threshold.to_d

      (free_by_item || free_by_threshold) ? 0.to_d : amount.to_d
    end

    def self.resolve_fee_context(order, config)
      case config.delivery_fee_kind
      when "fixed"
        [ config.amount, config.min_value_free_delivery, {} ]
      when "per_neighborhood"
        hood = order.order_address&.shop_delivery_neighborhood
        return [ nil, nil, {} ] if hood.blank?

        [ hood.amount, hood.min_value_free_delivery, { neighborhood_id: hood.id } ]
      when "per_km"
        distance_km = order.order_address&.distance_km
        return [ nil, nil, {} ] if distance_km.blank?

        tier = config.distance_tier_for(distance_km)
        return [ nil, nil, {} ] if tier.blank?

        [ tier.amount, config.free_delivery_minimum_for(tier), { distance_km: distance_km } ]
      else
        [ nil, nil, {} ]
      end
    end
    private_class_method :resolve_fee_context
  end
end
