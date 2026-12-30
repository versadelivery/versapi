class ShopListSerializer < ApplicationSerializer
  attributes :id, :name, :slug, :cellphone, :created_at, :billing_delinquent, :approved, :approved_at
  # Só o super admin usa este serializer: o motivo do bloqueio não pode ir para nenhum outro
  attributes :blocked_at, :blocked_reason, :address, *Shop::ADDRESS_FIELDS

  attribute :is_closed do |object|
    object.is_closed?
  end

  attribute :owner do |object|
    owner = object.main_owner
    owner ? { name: owner.name, email: owner.email, phone: owner.phone } : nil
  end

  attribute :referred_by do |object|
    next nil unless object.referred_by_shop_id
    { id: object.referred_by_shop_id, name: object.referred_by_shop&.name }
  end
end
