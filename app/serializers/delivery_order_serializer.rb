class DeliveryOrderSerializer < ApplicationSerializer
  attributes :id, :total_price, :payment_method, :withdrawal, :created_at, :left_for_delivery_at

  # Mesmos três campos do OrderSerializer
  attribute :observation, &:combined_observation
  attribute :order_observation, &:observation
  attribute :delivery_observation, &:visible_delivery_observation

  attribute :status do |object|
    object.status.to_s
  end

  attribute :shop do |object|
    shop = object.shop
    next nil unless shop

    {
      id: shop.id,
      name: shop.name,
      slug: shop.slug,
      address: shop.address,
      cellphone: shop.cellphone
    }
  end

  attribute :customer do |object|
    if object.customer.present?
      { name: object.customer.name, cellphone: object.customer.cellphone }
    else
      { name: object.customer_name || "Cliente PDV", cellphone: object.customer_phone || "N/A" }
    end
  end

  attribute :address do |object|
    OrderAddressSerializer.new(object.order_address)
  end

  attribute :items do |object|
    object.order_items.map do |item|
      { name: item.catalog_item&.name, quantity: item.quantity, item_type: item.item_type, weight: item.weight&.to_f, weight_total: item.weight_total, observation: item.observation }
    end
  end
end
