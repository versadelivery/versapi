require "rails_helper"

RSpec.describe TablesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns tables for the current shop" do
      create(:table, shop: shop)
      create(:table) # other shop

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end
  end

  describe "POST #create" do
    it "creates a table" do
      expect {
        post :create, params: { number: 1, capacity: 4, label: "Mesa 1" }
      }.to change { shop.tables.count }.by(1)
      expect(response).to have_http_status(:created)
    end
  end

  describe "PUT #update" do
    let!(:table) { create(:table, shop: shop, capacity: 4) }

    it "updates the table" do
      put :update, params: { id: table.id, capacity: 6 }
      expect(response).to have_http_status(:ok)
      expect(table.reload.capacity).to eq(6)
    end

    it "returns 404 for non-existent table" do
      put :update, params: { id: 999999, capacity: 6 }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE #destroy" do
    let!(:table) { create(:table, shop: shop) }

    it "destroys the table" do
      expect {
        delete :destroy, params: { id: table.id }
      }.to change { shop.tables.count }.by(-1)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "PATCH #update_positions" do
    let!(:table1) { create(:table, shop: shop) }
    let!(:table2) { create(:table, shop: shop) }

    it "updates positions" do
      patch :update_positions, params: {
        positions: [
          { id: table1.id, position_x: 10, position_y: 20 },
          { id: table2.id, position_x: 30, position_y: 40 }
        ]
      }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "DELETE #destroy rules" do
    let(:table) { create(:table, shop: shop) }

    it "refuses while the table has an open session" do
      create(:table_session, table: table, shop: shop)

      expect { delete :destroy, params: { id: table.id } }.not_to change(Table, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to eq("A mesa tem uma comanda aberta. Feche a comanda antes de excluir a mesa.")
    end

    it "refuses when closed sessions have orders (history would be lost)" do
      session = create(:table_session, :closed, table: table, shop: shop)
      create(:order, shop: shop, table_session: session)

      expect { delete :destroy, params: { id: table.id } }.not_to change(Table, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to include("histórico")
    end

    it "deletes a table whose closed sessions have no orders" do
      create(:table_session, :closed, table: table, shop: shop)

      expect { delete :destroy, params: { id: table.id } }.to change(Table, :count).by(-1)
      expect(response).to have_http_status(:ok)
    end
  end
end
