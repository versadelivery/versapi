class UserSerializer < ApplicationSerializer
  attributes :email, :name, :role, :phone

  attribute :shop do |object|
    ReducedShopSerializer.new(object.shop)
  end

  attribute :permissions do |object|
    object.serialized_permissions
  end

  attribute :permission_profile do |object|
    object.permission_profile
  end
end
