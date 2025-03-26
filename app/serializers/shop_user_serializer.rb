class ShopUserSerializer < ApplicationSerializer
  attributes :email, :name, :role

  attribute :shop do |object|
    ShopSerializer.new(object.shop)
  end
end
