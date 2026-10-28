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

    it "creates an item with barcode and scale_code and returns them to the admin" do
      post :create, params: valid_params.merge(item_type: "weight_per_kg", measure_interval: 0.1,
                                               min_weight: 0.1, max_weight: 10, barcode: "7908412514920", scale_code: 45)

      expect(response).to have_http_status(:created)
      attributes = JSON.parse(response.body).dig("data", "attributes")
      expect(attributes["barcode"]).to eq("7908412514920")
      expect(attributes["scale_code"]).to eq(45)
    end

    it "returns 422 with fields.barcode when the barcode is already used in the shop" do
      create(:catalog_item, catalog_group: catalog_group, barcode: "7908412514920")

      post :create, params: valid_params.merge(barcode: "7908412514920")

      expect(response).to have_http_status(:unprocessable_entity)
      body = JSON.parse(response.body)
      expect(body["fields"]["barcode"]).to include("já está em uso por outro item")
      expect(body["error"]).to include("Código de barras")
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

  describe "GET #code_check" do
    let!(:item) do
      create(:catalog_item, catalog_group: catalog_group, name: "Picanha", item_type: :weight_per_kg,
                            measure_interval: 0.1, min_weight: 0.1, max_weight: 10,
                            barcode: "7908412514920", scale_code: 45)
    end

    def check(params)
      get :code_check, params: params
      JSON.parse(response.body)
    end

    it "names the item that already uses the barcode and scale code" do
      body = check(barcode: "7908412514920", scale_code: "45")

      expect(response).to have_http_status(:ok)
      expect(body).to eq("barcode_item" => "Picanha", "scale_code_item" => "Picanha")
    end

    it "returns null for codes nobody uses" do
      expect(check(barcode: "7891000100103", scale_code: "46")).to eq("barcode_item" => nil, "scale_code_item" => nil)
    end

    it "ignores the item being edited" do
      expect(check(barcode: "7908412514920", except_id: item.id)).to include("barcode_item" => nil)
    end

    it "does not see items from other shops" do
      other_group = create(:catalog_group, shop: create(:shop, approved: true))
      create(:catalog_item, catalog_group: other_group, barcode: "7891000100103")

      expect(check(barcode: "7891000100103")).to include("barcode_item" => nil)
    end

    it "returns null for a blank code" do
      expect(check(barcode: "")).to eq("barcode_item" => nil, "scale_code_item" => nil)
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
