require "rails_helper"

RSpec.describe CatalogComplementGroupsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns complement groups for the current shop" do
      shop.catalog_complement_groups.create!(name: "Complementos")
      other_shop = create(:shop, approved: true)
      other_shop.catalog_complement_groups.create!(name: "Outros")

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end
  end

  describe "POST #create" do
    it "creates a complement group" do
      expect {
        post :create, params: { name: "Bebidas" }
      }.to change { shop.catalog_complement_groups.count }.by(1)
      expect(response).to have_http_status(:created)
    end

    it "returns 422 when name is missing" do
      post :create, params: { name: "" }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PUT #update" do
    let!(:group) { shop.catalog_complement_groups.create!(name: "Old Name") }

    it "updates the complement group" do
      put :update, params: { id: group.id, name: "New Name" }
      expect(response).to have_http_status(:ok)
      expect(group.reload.name).to eq("New Name")
    end

    it "returns 404 for another shop's group" do
      other_shop = create(:shop, approved: true)
      other_group = other_shop.catalog_complement_groups.create!(name: "Other Group")
      expect {
        put :update, params: { id: other_group.id, name: "Hack" }
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "POST #duplicate" do
    let!(:group) { shop.catalog_complement_groups.create!(name: "Molhos") }
    let!(:opt1) { group.catalog_complement_options.create!(name: "Barbecue", price: 3.5, position: 1) }
    let!(:opt2) { group.catalog_complement_options.create!(name: "Alho", price: 0, position: 2) }

    it "duplicates the complement group with options in the same order" do
      expect {
        post :duplicate, params: { id: group.id }
      }.to change { shop.catalog_complement_groups.count }.by(1)

      expect(response).to have_http_status(:created)
      attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(attrs["name"]).to eq("Molhos (Cópia)")
      expect(attrs["options"].map { |o| [ o["name"], o["price"] ] }).to eq([ [ "Barbecue", 3.5 ], [ "Alho", 0.0 ] ])
    end

    it "duplicates even when an option has a legacy nil price" do
      opt2.update_column(:price, nil)

      post :duplicate, params: { id: group.id }

      expect(response).to have_http_status(:created)
      attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(attrs["options"].last["price"]).to eq(0.0)
    end

    it "allows employee with catalog.manage permission and blocks employee without it" do
      manager = create(:user, shop: shop, role: :employee, permissions: [ "app.access", "catalog.manage" ])
      request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: manager).token}"

      post :duplicate, params: { id: group.id }
      expect(response).to have_http_status(:created)

      cashier = create(:user, shop: shop, role: :employee, permissions: [ "app.access", "pdv.manage" ])
      request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: cashier).token}"

      post :duplicate, params: { id: group.id }
      expect(response).to have_http_status(:forbidden)
    end

    it "returns 404 for another shop's complement group" do
      other_shop = create(:shop, approved: true)
      other_group = other_shop.catalog_complement_groups.create!(name: "Outra Loja")

      expect {
        post :duplicate, params: { id: other_group.id }
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "DELETE #destroy" do
    let!(:group) { shop.catalog_complement_groups.create!(name: "To Delete") }

    it "destroys the group" do
      expect {
        delete :destroy, params: { id: group.id }
      }.to change { shop.catalog_complement_groups.count }.by(-1)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe "deleting an option already used in an order" do
    let(:group) { shop.catalog_complement_groups.create!(name: "Molhos") }
    let!(:option) { group.catalog_complement_options.create!(name: "Barbecue", price: 2) }

    before { OrderItemComplement.create!(order_item: create(:order_item), catalog_complement_option: option) }

    it "answers 422 instead of a foreign key 500 when destroying the group" do
      delete :destroy, params: { id: group.id }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to include("pedidos")
      expect(CatalogComplementGroup.exists?(group.id)).to be true
    end
  end
end
