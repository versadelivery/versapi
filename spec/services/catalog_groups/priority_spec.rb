require "rails_helper"

RSpec.describe "catalog group priority" do
  let(:shop) { create(:shop) }
  let!(:a) { create(:catalog_group, shop: shop, priority: 1) }
  let!(:b) { create(:catalog_group, shop: shop, priority: 2) }
  let!(:c) { create(:catalog_group, shop: shop, priority: 3) }

  def order
    shop.catalog_groups.order(:priority).pluck(:id)
  end

  it "moves a group to the requested position and renumbers without ties" do
    CatalogGroups::Interactors::Update.call(shop: shop, group: c, params: { priority: "1" })

    expect(order).to eq([ c.id, a.id, b.id ])
    expect(shop.catalog_groups.order(:priority).pluck(:priority)).to eq([ 1, 2, 3 ])
  end

  it "clamps a position beyond the last group" do
    CatalogGroups::Interactors::Update.call(shop: shop, group: a, params: { priority: "99" })

    expect(order).to eq([ b.id, c.id, a.id ])
  end

  it "keeps other attributes when only the name changes" do
    CatalogGroups::Interactors::Update.call(shop: shop, group: b, params: { name: "Novo" })

    expect(b.reload.name).to eq("Novo")
    expect(order).to eq([ a.id, b.id, c.id ])
  end

  it "creates a group at the end when no priority is given" do
    created = CatalogGroups::Interactors::Create.call(shop: shop, params: { name: "Z" }).catalog_group

    expect(order.last).to eq(created.id)
    expect(created.reload.priority).to eq(4)
  end

  it "creates a group at the requested position" do
    created = CatalogGroups::Interactors::Create.call(shop: shop, params: { name: "Z", priority: "2" }).catalog_group

    expect(order).to eq([ a.id, created.id, b.id, c.id ])
  end

  it "closes the gap after destroying a group" do
    CatalogGroups::Interactors::Destroy.call(shop: shop, group: a)

    expect(shop.catalog_groups.order(:priority).pluck(:priority)).to eq([ 1, 2 ])
  end
end

RSpec.describe CatalogCategorySerializer do
  let(:category) { create(:catalog_category) }

  it "includes nested groups by default" do
    expect(described_class.new(category).serializable_hash[:data][:attributes]).to have_key(:groups)
  end

  it "omits nested groups when with_groups is false" do
    attributes = described_class.new(category, params: { admin: true, with_groups: false }).serializable_hash[:data][:attributes]

    expect(attributes).not_to have_key(:groups)
  end
end
