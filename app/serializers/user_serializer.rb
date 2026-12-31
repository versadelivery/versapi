class UserSerializer < ApplicationSerializer
  attributes :id, :email, :name, :phone

  attribute :role do |object, params|
    active_shop = params[:active_shop] || object.default_accessible_shop
    if object.master?
      "owner"
    else
      object.membership_for(active_shop)&.role || object.role
    end
  end

  attribute :is_master do |object|
    object.master?
  end

  attribute :active_shop_id do |object, params|
    (params[:active_shop] || object.default_accessible_shop)&.id
  end

  attribute :shop_ids do |object|
    object.accessible_shop_ids
  end

  attribute :group do |object|
    group = object.group
    next nil unless group

    {
      id: group.id,
      slug: group.slug,
      name: group.name,
      status: group.status,
      billing_delinquent: group.billing_delinquent?,
      delinquent_since: group.delinquent_since,
      max_auto_shops: ShopGroup::MAX_AUTO_SHOPS,
      active_shops_count: group.active_shops_count
    }
  end

  attribute :accessible_shops do |object|
    memberships_by_shop = object.shop_memberships.index_by(&:shop_id)
    object.accessible_shops.map do |shop|
      membership = memberships_by_shop[shop.id]
      {
        id: shop.id,
        slug: shop.slug,
        name: shop.name,
        status: shop.status,
        approved: shop.approved?,
        blocked: shop.blocked?,
        address: shop.address,
        cellphone: shop.cellphone,
        display_order: shop.display_order,
        role: object.master? ? "master" : (membership&.role || object.role),
        permissions: object.master? ? User::PERMISSION_KEYS : (membership&.effective_permissions || object.effective_permissions)
      }
    end
  end

  attribute :shop do |object, params|
    active_shop = params[:active_shop] || object.default_accessible_shop || object.shop
    active_shop ? ReducedShopSerializer.new(active_shop) : nil
  end

  attribute :permissions do |object, params|
    active_shop = params[:active_shop] || object.default_accessible_shop
    object.serialized_permissions(active_shop)
  end

  attribute :permission_profile do |object, params|
    active_shop = params[:active_shop] || object.default_accessible_shop
    object.permission_profile(active_shop)
  end
end
