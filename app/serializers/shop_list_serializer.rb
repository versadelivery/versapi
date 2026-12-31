class ShopListSerializer < ApplicationSerializer
  attributes :id, :group_id, :status, :display_order, :name, :slug, :cellphone, :created_at, :approved, :approved_at
  # Só o super admin usa este serializer: o motivo do bloqueio não pode ir para nenhum outro
  attributes :blocked_at, :blocked_reason, :address, *Shop::ADDRESS_FIELDS

  attribute :billing_delinquent do |object|
    object.billing_delinquent?
  end

  attribute :group_name do |object|
    object.group&.name
  end

  attribute :group_slug do |object|
    object.group&.slug
  end

  attribute :pending_branch_approval do |object|
    object.pending_branch_approval?
  end

  attribute :is_closed do |object|
    object.is_closed?
  end

  attribute :owner do |object|
    owner = object.main_owner
    owner ? { name: owner.name, email: owner.email, phone: owner.phone } : nil
  end

  attribute :referred_by do |object|
    ref_group = object.group&.referred_by_group
    if ref_group
      primary = ref_group.primary_shop
      { id: primary&.id || object.referred_by_shop_id, name: ref_group.name }
    elsif object.referred_by_shop_id
      { id: object.referred_by_shop_id, name: object.referred_by_shop&.name }
    end
  end
end
