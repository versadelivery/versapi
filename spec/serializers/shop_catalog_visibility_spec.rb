require "rails_helper"

RSpec.describe ShopSerializer do
  let(:shop) { create(:shop, approved: true) }

  def group_names
    data = described_class.new(shop.reload).serializable_hash
    data[:data][:attributes][:catalog_groups].map { |group| group[:attributes][:name] }
  end

  it "hides groups that belong to an inactive category, even when no category is active" do
    inactive = create(:catalog_category, shop: shop, active: false)
    create(:catalog_group, shop: shop, name: "Dentro de inativa", catalog_category: inactive)
    create(:catalog_group, shop: shop, name: "Sem categoria")

    expect(group_names).to eq([ "Sem categoria" ])
  end

  it "keeps groups of active categories" do
    active = create(:catalog_category, shop: shop)
    create(:catalog_group, shop: shop, name: "Dentro de ativa", catalog_category: active)

    expect(group_names).to eq([ "Dentro de ativa" ])
  end

  it "exposes the category availability so the storefront can hide it on the other days" do
    create(:catalog_category, shop: shop, name: "Só sábado", sunday_active: false)

    category = described_class.new(shop.reload).serializable_hash[:data][:attributes][:catalog_categories].first
    expect(category[:attributes]).to include(name: "Só sábado", sunday_active: false, saturday_active: true)
  end
end
