require "rails_helper"

RSpec.describe UsersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:owner) { create(:user, shop: shop, role: :owner) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: owner)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns users from the current shop" do
      create(:user, shop: shop, role: :employee)
      other_shop = create(:shop, approved: true)
      create(:user, shop: other_shop)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      # owner + employee from this shop only
      expect(data.length).to eq(2)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "authorization" do
    let(:employee) { create(:user, shop: shop, role: :employee, permissions: [ "app.access", "orders.view" ]) }

    it "rejects users without users.manage" do
      result = Auth::Jwt::EncodeToken.call(user: employee)
      request.headers["Authorization"] = "Bearer #{result.token}"

      get :index

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("PERMISSION_DENIED")
    end
  end

  describe "GET #show" do
    let!(:employee) { create(:user, shop: shop, role: :employee) }

    it "returns the user" do
      get :show, params: { id: employee.id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]["id"]).to eq(employee.id.to_s)
    end

    it "raises error for user from another shop" do
      other_user = create(:user)
      expect {
        get :show, params: { id: other_user.id }
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "POST #create" do
    let(:valid_params) do
      {
        user: {
          name: "New Employee",
          email: "employee@shop.com",
          password: "password123",
          role: "employee",
          permissions: [ "app.access", "orders.view", "orders.manage" ]
        }
      }
    end

    it "creates a user for the current shop" do
      expect {
        post :create, params: valid_params
      }.to change { shop.users.count }.by(1)
      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["data"]["attributes"]["permissions"]).to eq([ "app.access", "orders.view", "orders.manage" ])
    end

    it "returns 422 on failure" do
      post :create, params: { user: { name: "", email: "", password: "" } }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PUT #update" do
    let!(:employee) { create(:user, shop: shop, role: :employee, name: "Old Name") }

    it "updates the user" do
      put :update, params: { id: employee.id, user: { name: "New Name" } }
      expect(response).to have_http_status(:ok)
      expect(employee.reload.name).to eq("New Name")
    end

    it "does not update a user from another shop" do
      other_user = create(:user, name: "Other")
      expect {
        put :update, params: { id: other_user.id, user: { name: "Hacked" } }
      }.to raise_error(ActiveRecord::RecordNotFound)
      expect(other_user.reload.name).to eq("Other")
    end

    it "blocks demoting the last owner" do
      put :update, params: { id: owner.id, user: { role: "employee" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(owner.reload).to be_owner
    end

    context "when the actor is a non-owner with users.manage" do
      let(:manager) { create(:user, shop: shop, role: :employee, permissions: [ "app.access", "users.manage" ]) }

      before do
        result = Auth::Jwt::EncodeToken.call(user: manager)
        request.headers["Authorization"] = "Bearer #{result.token}"
      end

      it "cannot edit an owner" do
        put :update, params: { id: owner.id, user: { password: "newpass123" } }
        expect(response).to have_http_status(:forbidden)
      end

      it "cannot promote to owner" do
        put :update, params: { id: employee.id, user: { role: "owner" } }
        expect(response).to have_http_status(:forbidden)
        expect(employee.reload).to be_employee
      end
    end
  end

  describe "DELETE #destroy" do
    let!(:employee) { create(:user, shop: shop, role: :employee) }

    it "destroys the user" do
      expect {
        delete :destroy, params: { id: employee.id }
      }.to change { shop.users.count }.by(-1)
      expect(response).to have_http_status(:ok)
    end

    it "does not allow deleting yourself" do
      expect {
        delete :destroy, params: { id: owner.id }
      }.not_to change { shop.users.count }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "does not allow a non-owner to delete an owner" do
      manager = create(:user, shop: shop, role: :employee, permissions: [ "app.access", "users.manage" ])
      result = Auth::Jwt::EncodeToken.call(user: manager)
      request.headers["Authorization"] = "Bearer #{result.token}"

      delete :destroy, params: { id: owner.id }

      expect(response).to have_http_status(:forbidden)
    end
  end
end
