class ShopSerializer < ApplicationSerializer
  attributes :cellphone, :name, :slug

  attribute :catalog_groups do |object|
    CatalogGroupSerializer.new(object.catalog_groups)
  end

  attribute :shop_delivery_config do |object|
    ShopDeliveryConfigSerializer.new(object.shop_delivery_config)
  end

  attribute :shop_payment_config do |object|
    ShopPaymentConfigSerializer.new(object.shop_payment_config)
  end
end
