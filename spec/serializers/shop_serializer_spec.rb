require "rails_helper"

RSpec.describe ShopSerializer do
  let(:shop) { create(:shop, name: "Test Shop", cellphone: "(11) 99999-9999") }
  let(:serializer) { described_class.new(shop) }
  let(:serialization) { serializer.serializable_hash }

  it "serializes the expected attributes" do
    expect(serialization[:data][:attributes]).to include(
      name: "Test Shop",
      cellphone: "(11) 99999-9999"
    )
  end

  it "lists groups by lowest priority first and categories by highest priority first" do
    create(:catalog_group, shop: shop, name: "Last", priority: 200)
    create(:catalog_group, shop: shop, name: "First", priority: 1)
    create(:catalog_category, shop: shop, name: "Low", priority: 1)
    create(:catalog_category, shop: shop, name: "High", priority: 9)

    attributes = serialization[:data][:attributes]
    expect(attributes[:catalog_groups].map { |g| g[:attributes][:name] }).to eq(%w[First Last])
    expect(attributes[:catalog_categories].map { |c| c[:attributes][:name] }).to eq(%w[High Low])
  end
end
