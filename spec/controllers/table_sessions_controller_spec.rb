require "rails_helper"

RSpec.describe TableSessionsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:table) { create(:table, shop: shop, active: true) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns table sessions for the current shop" do
      create(:table_session, table: table, shop: shop, opened_by: user)
      get :index
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET #show" do
    let!(:session) { create(:table_session, table: table, shop: shop, opened_by: user) }

    it "returns the table session" do
      get :show, params: { id: session.id }
      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for non-existent session" do
      get :show, params: { id: 999999 }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST #open" do
    it "opens a table session" do
      expect {
        post :open, params: { table_id: table.id, customer_count: 2 }
      }.to change { shop.table_sessions.count }.by(1)
      expect(response).to have_http_status(:created)
    end

    it "returns 422 for already occupied table" do
      create(:table_session, table: table, shop: shop, opened_by: user, status: :open)
      post :open, params: { table_id: table.id }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "returns 422 for inactive table" do
      inactive_table = create(:table, shop: shop, active: false)
      post :open, params: { table_id: inactive_table.id }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "POST #close" do
    let!(:session) { create(:table_session, table: table, shop: shop, opened_by: user, status: :open) }

    it "closes the table session" do
      post :close, params: { id: session.id }
      expect(response).to have_http_status(:ok)
      expect(session.reload.status).to eq("closed")
    end

    it "returns 422 for already closed session" do
      session.update!(status: :closed, closed_at: Time.current)
      post :close, params: { id: session.id }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
