class UserSerializer < ApplicationSerializer
  attributes :email, :name, :role

  attribute :shop do |object|
    ReducedShopSerializer.new(object.shop)
  end
end
