require "rails_helper"

RSpec.describe UserSerializer do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, name: "John Doe", email: "john@example.com", role: "employee", permissions: [ "app.access", "orders.view", "orders.manage" ]) }
  let(:serializer) { described_class.new(user).serializable_hash }
  let(:serializer_shop) { serializer[:data][:attributes][:shop].serializable_hash }

  it "serializes the expected attributes" do
    expect(serializer[:data][:attributes]).to include(
      name: "John Doe",
      email: "john@example.com",
      role: "employee",
      permissions: [ "app.access", "orders.view", "orders.manage" ],
      permission_profile: "cozinheiro"
    )
  end

  it "includes the shop relationship" do
    expect(serializer[:data][:attributes][:shop]).to be_present
    expect(serializer_shop[:data][:attributes]).to include(
      name: shop.name,
      cellphone: shop.cellphone
    )
  end
end
