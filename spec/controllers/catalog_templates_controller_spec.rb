require "rails_helper"

RSpec.describe CatalogTemplatesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:category) { CatalogTemplates::Template.tree.first }
  let(:group) { category[:groups].first }

  before do
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
  end

  it "lists the template tree" do
    get :show

    expect(response).to have_http_status(:ok)
    first = JSON.parse(response.body)["categories"].first
    expect(first["name"]).to eq("Carnes Bovinas")
    expect(first["groups"].first["items"].first).to include("key" => "patinho", "unit" => "kg")
  end

  it "creates only the selected category, groups and items, inactive and without price" do
    items = group[:items].first(2).map { |item| item[:key] }

    post :apply, params: { selection: { category[:key] => { group[:key] => items } } }

    expect(response).to have_http_status(:ok), response.body
    expect(JSON.parse(response.body)).to eq("categories" => 1, "groups" => 1, "items" => 2)
    expect(shop.catalog_categories.pluck(:name)).to eq([ category[:name] ])
    expect(shop.catalog_groups.count).to eq(1)
    created = shop.catalog_groups.first.catalog_items.order(:priority)
    expect(created.map(&:name)).to eq(group[:items].first(2).map { |item| item[:name] })
    expect(created.map(&:active)).to all(be false)
    expect(created.map(&:price)).to all(be_nil)
    expect(created.first).to have_attributes(item_type: "weight_per_kg", min_weight: 0.1, max_weight: 5, measure_interval: 0.1, priority: 1)
  end

  it "skips a group with no item selected" do
    post :apply, params: { selection: { category[:key] => { group[:key] => [] } } }

    expect(JSON.parse(response.body)).to eq("categories" => 0, "groups" => 0, "items" => 0)
  end

  it "is idempotent and keeps the shop's own data" do
    own = create(:catalog_group, shop: shop, name: group[:name])
    selection = { selection: { category[:key] => { group[:key] => [ group[:items].first[:key] ] } } }

    2.times { post :apply, params: selection }

    expect(shop.catalog_groups.where(name: group[:name]).count).to eq(1)
    expect(own.catalog_items.where(name: group[:items].first[:name]).count).to eq(1)
  end

  it "does not touch another shop" do
    other = create(:shop)
    post :apply, params: { selection: { category[:key] => { group[:key] => [ group[:items].first[:key] ] } } }

    expect(other.catalog_groups.count).to eq(0)
  end
end
