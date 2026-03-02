require "rails_helper"

RSpec.describe Reports::CashRegisterStatementController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:cash_register) { create(:cash_register, shop: shop) }

    before do
      create(:cash_register_transaction, cash_register: cash_register, kind: :opening, amount: 100.0, description: "Abertura")
      create(:cash_register_transaction, cash_register: cash_register, kind: :order_cash, amount: 50.0, description: "Pedido #1")
      create(:cash_register_transaction, cash_register: cash_register, kind: :draw_cash, amount: 20.0, description: "Sangria")
    end

    it "returns success" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      expect(response).to have_http_status(:ok)
    end

    it "returns transactions array" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["transactions"]).to be_an(Array)
      expect(body["transactions"].length).to eq(3)
    end

    it "returns summary with balance" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_entries",
        "total_exits",
        "balance",
        "transaction_count"
      )
    end

    it "classifies transactions correctly" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      entries = body["transactions"].select { |t| t["type"] == "entry" }
      exits = body["transactions"].select { |t| t["type"] == "exit" }
      expect(entries.length).to eq(2)
      expect(exits.length).to eq(1)
    end

    it "excludes transactions from other shops" do
      other_shop = create(:shop)
      other_register = create(:cash_register, shop: other_shop)
      create(:cash_register_transaction, cash_register: other_register, kind: :order_cash, amount: 999.0)

      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["transactions"].length).to eq(3)
    end
  end

  describe "GET #index without authentication" do
    it "returns unauthorized" do
      request.headers["Authorization"] = nil

      get :index, params: { start_date: "2026-01-01", end_date: "2026-01-31" }

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
