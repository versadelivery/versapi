require "rails_helper"

RSpec.describe FiscalNotesController, type: :controller do
  let(:shop)  { create(:shop, approved: true) }
  let(:user)  { create(:user, shop: shop) }
  let(:order) { create(:order, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns fiscal notes for current shop only" do
      other_shop  = create(:shop)
      other_order = create(:order, shop: other_shop)
      create(:fiscal_note, :issued, shop: shop,       order: order)
      create(:fiscal_note, :issued, shop: other_shop, order: other_order)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end

    it "returns notes in reverse chronological order" do
      order2 = create(:order, shop: shop)
      note1  = create(:fiscal_note, shop: shop, order: order,  created_at: 2.hours.ago)
      note2  = create(:fiscal_note, shop: shop, order: order2, created_at: 1.hour.ago)

      get :index

      data = JSON.parse(response.body)["data"]
      expect(data.first["id"].to_i).to eq(note2.id)
    end
  end

  describe "GET #show" do
    let!(:note) { create(:fiscal_note, :issued, shop: shop, order: order) }

    it "returns the fiscal note" do
      get :show, params: { id: note.id }
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data["id"].to_i).to eq(note.id)
      expect(data["attributes"]["status"]).to eq("issued")
      expect(data["attributes"]["status_label"]).to eq("Emitida")
    end

    it "does not return notes from other shops" do
      other_shop  = create(:shop)
      other_order = create(:order, shop: other_shop)
      other_note  = create(:fiscal_note, shop: other_shop, order: other_order)

      expect { get :show, params: { id: other_note.id } }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "POST #retry" do
    let!(:note) { create(:fiscal_note, :error, shop: shop, order: order) }

    context "when retry succeeds" do
      before do
        fiscal_config = create(:shop_fiscal_config, shop: shop, enabled: true)
        shop.create_shop_billing_config!(document: "11.222.333/0001-81", billing_email: "t@t.com")
        allow_any_instance_of(Faraday::Connection).to receive(:post)
          .and_return(instance_double(Faraday::Response, status: 202, body: { id: "nfe_retry" }))
      end

      it "returns ok" do
        post :retry, params: { id: note.id }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["ok"]).to be true
      end
    end

    context "when retry fails" do
      before { create(:shop_fiscal_config, shop: shop, enabled: false) }

      it "returns unprocessable entity" do
        post :retry, params: { id: note.id }
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
