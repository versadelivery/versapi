require "rails_helper"

RSpec.describe CashRegistersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns only cash registers for the current shop" do
      create(:cash_register, shop: shop)
      other_shop = create(:shop)
      create(:cash_register, shop: other_shop)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end
  end

  describe "GET #show" do
    it "returns the cash register for the current shop" do
      cash_register = create(:cash_register, shop: shop)

      get :show, params: { id: cash_register.id }

      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for another shop's cash register" do
      other_shop = create(:shop)
      cash_register = create(:cash_register, shop: other_shop)

      expect {
        get :show, params: { id: cash_register.id }
      }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "POST #open_cash_register" do
    it "opens a new cash register" do
      expect {
        post :open_cash_register
      }.to change { shop.cash_registers.count }.by(1)

      expect(response).to have_http_status(:ok)
    end

    it "returns error if already open" do
      create(:cash_register, shop: shop)

      post :open_cash_register

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to eq("Cash register already opened")
    end
  end

  describe "POST #close_cash_register" do
    it "closes the current cash register" do
      cash_register = create(:cash_register, shop: shop)

      post :close_cash_register

      expect(response).to have_http_status(:ok)
      expect(cash_register.reload.closed_at).to be_present
    end

    it "returns the closed cash register data" do
      create(:cash_register, shop: shop)

      post :close_cash_register

      data = JSON.parse(response.body)["data"]
      expect(data["attributes"]["closed_at"]).to be_present
    end

    it "returns 404 if no cash register is open" do
      post :close_cash_register

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST #manual_entry" do
    let!(:cash_register) { create(:cash_register, shop: shop) }

    it "creates a transaction in the current cash register" do
      expect {
        post :manual_entry, params: { kind: "opening", amount: 100.0, description: "Abertura" }
      }.to change { cash_register.cash_register_transactions.count }.by(1)

      expect(response).to have_http_status(:ok)
    end

    it "returns 404 if no cash register is open" do
      cash_register.close_cash_register

      post :manual_entry, params: { kind: "opening", amount: 100.0, description: "Abertura" }

      expect(response).to have_http_status(:not_found)
    end
  end
end
