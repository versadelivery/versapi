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
