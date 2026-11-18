require "rails_helper"

RSpec.describe CatalogItemWithGroupSerializer do
  let(:shop) { create(:shop) }
  let(:group) { create(:catalog_group, shop: shop, name: "Pizzas") }
  let(:item) do
    create(:catalog_item,
      catalog_group: group,
      name: "Margherita",
      active: true,
      price: 35.0,
      priority: 1)
  end
  let(:serializer) { described_class.new(item) }
  let(:serialization) { serializer.serializable_hash }
  let(:attrs) { serialization[:data][:attributes] }

  it "serializes basic item attributes" do
    expect(attrs[:name]).to eq("Margherita")
    expect(attrs[:active]).to be true
    expect(attrs[:price]).to eq(35.0)
    expect(attrs[:priority]).to eq(1)
  end

  it "exposes barcode and scale_code, which the edit form loads from this payload" do
    weighed = create(:catalog_item, catalog_group: group, item_type: :weight_per_kg, barcode: "7908412514920", scale_code: 45)

    attributes = described_class.new(weighed).serializable_hash[:data][:attributes]

    expect(attributes).to include(barcode: "7908412514920", scale_code: 45)
  end

  it "includes an image_url attribute (nil when no image)" do
    expect(attrs).to have_key(:image_url)
    expect(attrs[:image_url]).to be_nil
  end

  it "includes the group" do
    expect(attrs[:group]).to be_present
  end

  it "includes extra, prepare_method, steps, shared_complements" do
    expect(attrs).to have_key(:extra)
    expect(attrs).to have_key(:prepare_method)
    expect(attrs).to have_key(:steps)
    expect(attrs).to have_key(:shared_complements)
  end

  it "includes ingredient-related attributes" do
    expect(attrs).to have_key(:has_out_of_stock_ingredient)
    expect(attrs).to have_key(:ingredients)
    expect(attrs[:has_out_of_stock_ingredient]).to be false
    expect(attrs[:ingredients]).to eq([])
  end
end

RSpec.describe CatalogGroupSerializer, "channel availability" do
  it "keeps items hidden from the catalog out of the public payload but in the admin one" do
    group = create(:catalog_group)
    create(:catalog_item, catalog_group: group, name: "Só PDV", available_catalog: false)
    create(:catalog_item, catalog_group: group, name: "Normal")

    names = ->(params) { described_class.new(group, params: params).serializable_hash[:data][:attributes][:items].map { |i| i[:attributes][:name] } }

    expect(names.call({})).to eq([ "Normal" ])
    expect(names.call({ admin: true })).to contain_exactly("Só PDV", "Normal")
  end
end
