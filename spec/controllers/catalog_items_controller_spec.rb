require "rails_helper"

RSpec.describe CatalogItemsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "POST #create" do
    let(:valid_params) do
      {
        name: "Test Item",
        price: 15.0,
        item_type: "unit",
        catalog_group_id: catalog_group.id
      }
    end

    it "creates a catalog item" do
      expect {
        post :create, params: valid_params
      }.to change(CatalogItem, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    it "returns 422 on failure" do
      allow(CatalogItems::Interactors::Create).to receive(:call).and_return(
        double(success?: false, error: "Invalid params", fields: {})
      )
      post :create, params: valid_params
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "DELETE #destroy" do
    let!(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }

    it "destroys the catalog item" do
      expect {
        delete :destroy, params: { id: catalog_item.id }
      }.to change(CatalogItem, :count).by(-1)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "PUT #update" do
    let!(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, name: "Old Name") }

    it "updates the catalog item" do
      put :update, params: { id: catalog_item.id, name: "New Name" }
      expect(response).to have_http_status(:ok)
      expect(catalog_item.reload.name).to eq("New Name")
    end
  end

  describe "POST #duplicate" do
    let!(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, name: "Item Original") }

    it "creates a copy of the catalog item" do
      expect {
        post :duplicate, params: { id: catalog_item.id }
      }.to change(CatalogItem, :count).by(1)
      expect(response).to have_http_status(:created)
    end
  end

  describe "PATCH #reorder" do
    let!(:item1) { create(:catalog_item, catalog_group: catalog_group) }
    let!(:item2) { create(:catalog_item, catalog_group: catalog_group) }

    it "reorders items" do
      patch :reorder, params: {
        catalog_group_id: catalog_group.id,
        ordered_ids: [ item2.id, item1.id ]
      }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "authentication" do
    it "returns 401 without token" do
      request.headers["Authorization"] = nil
      post :create, params: { name: "test" }
      expect(response).to have_http_status(:unauthorized)
    end
  end
end

RSpec.describe CatalogItemsController, type: :controller do
  describe "price and activation" do
    let(:shop) { create(:shop, approved: true) }
    let(:user) { create(:user, shop: shop) }
    let(:group) { create(:catalog_group, shop: shop) }

    before do
      request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
    end

    it "accepts an inactive item with no price" do
      item = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)

      expect(item.reload.price).to be_nil
      expect(item.starting_price).to eq(0)
    end

    it "refuses to activate an item without price or with price zero" do
      item = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)

      expect(item.update(active: true)).to be false

      item.assign_attributes(active: true, price: 0)
      expect(item).not_to be_valid
    end

    it "refuses to create an active item with price zero, unless a required step sets the price" do
      expect(build(:catalog_item, catalog_group: group, active: true, price: 0, price_with_discount: nil)).not_to be_valid

      stepped = build(:catalog_item, catalog_group: group, active: true, price: 0, price_with_discount: nil)
      stepped.catalog_item_steps.build(name: "Monte", required: true)
      expect(stepped).to be_valid
    end

    it "stores nil, never zero, for an inactive item saved with price zero in bulk" do
      item = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)

      patch :bulk_update, params: { items: [ { id: item.id, price: "0", active: false } ] }, as: :json

      expect(response).to have_http_status(:ok)
      expect(item.reload.price).to be_nil
    end

    it "bulk updates prices and activation in one transaction" do
      a = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)
      b = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)

      patch :bulk_update, params: { items: [ { id: a.id, price: "38.9", active: true }, { id: b.id, price: "12" } ] }, as: :json

      expect(response).to have_http_status(:ok), response.body
      expect(a.reload).to have_attributes(price: 38.9, active: true)
      expect(b.reload).to have_attributes(price: 12.0, active: false)
    end

    it "saves nothing when one row is invalid and reports which" do
      a = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)
      b = create(:catalog_item, catalog_group: group, active: false, price: nil, price_with_discount: nil)

      patch :bulk_update, params: { items: [ { id: a.id, price: "5", active: false }, { id: b.id, price: "", active: true } ] }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to eq(b.id.to_s => "Preço: Defina o preço para ativar")
      expect(a.reload.price).to be_nil
    end

    it "ignores items from another shop" do
      foreign = create(:catalog_item, active: false, price: nil, price_with_discount: nil)

      patch :bulk_update, params: { items: [ { id: foreign.id, price: "5", active: false } ] }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(foreign.reload.price).to be_nil
    end
  end
end
