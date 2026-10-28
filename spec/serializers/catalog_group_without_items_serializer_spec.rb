require "rails_helper"

RSpec.describe CatalogGroupWithoutItemsSerializer do
  let(:shop) { create(:shop) }
  let(:group) { create(:catalog_group, shop: shop, name: "Pizzas", description: "Nossas pizzas", priority: 2) }
  let(:serializer) { described_class.new(group) }
  let(:serialization) { serializer.serializable_hash }

  it "serializes name, description and priority" do
    attrs = serialization[:data][:attributes]
    expect(attrs[:name]).to eq("Pizzas")
    expect(attrs[:description]).to eq("Nossas pizzas")
    expect(attrs[:priority]).to eq(2)
  end
end
