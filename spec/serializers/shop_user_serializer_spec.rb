require "rails_helper"

RSpec.describe ShopUserSerializer do
  let(:shop) { create(:shop) }
  let(:shop_user) { create(:shop_user, shop: shop, name: "John Doe", email: "john@example.com", role: "owner") }
  let(:serializer) { described_class.new(shop_user).serializable_hash }
  let(:serializer_shop) { serializer[:data][:attributes][:shop].serializable_hash }

  it "serializes the expected attributes" do
    expect(serializer[:data][:attributes]).to include(
      name: "John Doe",
      email: "john@example.com",
      role: "owner"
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
