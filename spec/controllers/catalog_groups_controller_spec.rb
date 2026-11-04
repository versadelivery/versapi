require "rails_helper"

RSpec.describe CatalogGroupsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:token) { JWT.encode({ user_id: user.id }, ENV["JWT_SECRET"], "HS256") }

  before do
    request.headers["Authorization"] = "Bearer #{token}"
  end

  describe "GET #index" do
    let!(:catalog_group1) { create(:catalog_group, shop: shop, priority: 2) }
    let!(:catalog_group2) { create(:catalog_group, shop: shop, priority: 1) }
    let!(:catalog_group3) { create(:catalog_group, shop: shop, priority: 3) }

    it "returns catalog groups" do
      get :index

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"].length).to eq(3)
      expect(JSON.parse(response.body)["data"].map { |group| group["attributes"]["priority"] })
        .to eq([ 1, 2, 3 ])
    end
  end

  describe "POST #create" do
    let(:valid_params) do
      {
        name: "Test Group",
        description: "Test Description",
        priority: 1
      }
    end

    context "when params are valid" do
      it "creates a catalog group" do
        expect {
          post :create, params: valid_params
        }.to change(CatalogGroup, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)["data"]["attributes"]).to include(
          "name" => "Test Group",
          "description" => "Test Description",
          "priority" => 1
        )
      end
    end

    context "when params are invalid" do
      let(:invalid_params) do
        {
          catalog_group: {
            name: "",
            priority: -1
          }
        }
      end

      it "returns error message" do
        post :create, params: invalid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error")
      end
    end
  end

  describe "DELETE #destroy" do
    let!(:catalog_group) { create(:catalog_group, shop: shop) }

    context "when group exists and belongs to shop" do
      it "deletes the catalog group" do
        delete :destroy, params: { id: catalog_group.id }

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to include("message" => "Catalog group deleted successfully")
      end
    end

    context "when group does not exist" do
      it "returns not found" do
        delete :destroy, params: { id: 0 }

        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to include("error" => "Catalog group not found")
      end
    end

    context "when group belongs to another shop" do
      let(:other_shop) { create(:shop) }
      let!(:catalog_group) { create(:catalog_group, shop: other_shop) }

      it "is not found" do
        delete :destroy, params: { id: catalog_group.id }

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "PUT #update" do
    let!(:catalog_group) { create(:catalog_group, shop: shop) }

    context "when params are valid" do
      it "updates the catalog group" do
        put :update, params: { id: catalog_group.id, name: "New Name" }

        expect(response).to have_http_status(:ok)
        expect(catalog_group.reload.name).to eq("New Name")
      end
    end

    context "when params are invalid" do
      it "returns error message" do
        put :update, params: { id: catalog_group.id, name: ""  }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error")
      end
    end

    context "when group belongs to another shop" do
      let(:other_shop) { create(:shop) }
      let!(:catalog_group) { create(:catalog_group, shop: other_shop) }

      it "is not found" do
        put :update, params: { id: catalog_group.id, name: "New Name" }

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "references to other shops" do
    let(:stranger_shop) { create(:shop, approved: true) }

    it "rejects a category from another shop on create" do
      foreign = stranger_shop.catalog_categories.create!(name: "Alheia")

      expect {
        post :create, params: { name: "Meu grupo", catalog_category_id: foreign.id }
      }.not_to change(CatalogGroup, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "answers 404 when updating or deleting a group of another shop" do
      foreign = create(:catalog_group, shop: stranger_shop)

      put :update, params: { id: foreign.id, name: "Invadido" }
      expect(response).to have_http_status(:not_found)

      delete :destroy, params: { id: foreign.id }
      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.name).not_to eq("Invadido")
    end
  end
end
