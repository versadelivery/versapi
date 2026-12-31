class ShopGroupSerializer < ApplicationSerializer
  attributes :id, :name, :slug, :status, :billing_delinquent, :delinquent_since, :referral_code, :created_at, :updated_at

  attribute :max_auto_shops do
    ShopGroup::MAX_AUTO_SHOPS
  end

  attribute :active_shops_count do |object|
    object.active_shops_count
  end

  attribute :published_shops_count do |object|
    object.published_shops_count
  end

  attribute :next_requires_approval do |object|
    object.next_shop_requires_approval?
  end
end
