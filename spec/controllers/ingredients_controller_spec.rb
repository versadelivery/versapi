require "rails_helper"

RSpec.describe IngredientsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns only the current shop's ingredients" do
      create(:ingredient, shop: shop, name: "Queijo")
      create(:ingredient, name: "Presunto") # other shop

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
      expect(data.first["attributes"]["name"]).to eq("Queijo")
    end
  end

  describe "POST #create" do
    it "creates an ingredient for the current shop" do
      expect {
        post :create, params: { name: "Tomate" }
      }.to change { shop.ingredients.count }.by(1)
      expect(response).to have_http_status(:created)
    end

    it "returns 422 when name is missing" do
      post :create, params: { name: "" }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "returns 422 for duplicate name in same shop" do
      create(:ingredient, shop: shop, name: "Tomate")
      post :create, params: { name: "Tomate" }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PUT #update" do
    let!(:ingredient) { create(:ingredient, shop: shop, name: "Old Name") }

    it "updates the ingredient" do
      put :update, params: { id: ingredient.id, name: "New Name" }
      expect(response).to have_http_status(:ok)
      expect(ingredient.reload.name).to eq("New Name")
    end

    it "returns 404 for another shop's ingredient" do
      other_ingredient = create(:ingredient) # other shop
      expect {
        put :update, params: { id: other_ingredient.id, name: "Hack" }
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "DELETE #destroy" do
    let!(:ingredient) { create(:ingredient, shop: shop) }

    it "destroys the ingredient" do
      expect {
        delete :destroy, params: { id: ingredient.id }
      }.to change { shop.ingredients.count }.by(-1)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe "PATCH #toggle_stock" do
    let!(:ingredient) { create(:ingredient, shop: shop, in_stock: true) }

    it "toggles ingredient stock status" do
      patch :toggle_stock, params: { id: ingredient.id }
      expect(response).to have_http_status(:ok)
      expect(ingredient.reload.in_stock).to be false
    end

    it "toggles back to in_stock" do
      ingredient.update!(in_stock: false)
      patch :toggle_stock, params: { id: ingredient.id }
      expect(ingredient.reload.in_stock).to be true
    end
  end
end
