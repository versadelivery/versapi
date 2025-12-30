class ShopListSerializer < ApplicationSerializer
  attributes :id, :name, :slug, :cellphone, :created_at, :billing_delinquent, :approved, :approved_at

  attribute :is_closed do |object|
    object.is_closed?
  end

  attribute :owner do |object|
    owner = object.users.find_by(role: :owner)
    owner ? { name: owner.name, email: owner.email } : nil
  end
end
