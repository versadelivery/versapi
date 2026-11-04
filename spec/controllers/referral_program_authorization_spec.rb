require "rails_helper"

# O programa de indicacoes expoe dinheiro e a chave PIX de repasse: so quem tem
# finance.view le, e so quem tem settings.manage altera os dados de recebimento.
RSpec.shared_examples "finance gated" do |action, params = {}|
  it "rejects users without finance.view" do
    authenticate(employee_without_finance)
    get action, params: params
    expect(response).to have_http_status(:forbidden)
    expect(JSON.parse(response.body)["code"]).to eq("PERMISSION_DENIED")
  end

  it "allows users with finance.view" do
    authenticate(employee_with_finance)
    get action, params: params
    expect(response).to have_http_status(:ok)
  end

  it "allows the owner" do
    authenticate(owner)
    get action, params: params
    expect(response).to have_http_status(:ok)
  end
end

RSpec.describe "Referral program authorization", type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:owner) { create(:user, shop: shop, role: :owner) }
  let(:employee_without_finance) { create(:user, shop: shop, role: :employee, permissions: [ "app.access", "orders.view" ]) }
  let(:employee_with_finance) { create(:user, shop: shop, role: :employee, permissions: [ "app.access", "finance.view" ]) }

  def authenticate(user)
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
  end

  describe ReferralsController, type: :controller do
    include_examples "finance gated", :index
  end

  describe CommissionsController, type: :controller do
    include_examples "finance gated", :index
    include_examples "finance gated", :summary
  end

  describe CommissionPayoutsController, type: :controller do
    include_examples "finance gated", :index
  end

  describe ShopResellerConfigsController, type: :controller do
    include_examples "finance gated", :show

    describe "PUT #update" do
      let(:payload) { { shop_reseller_config: { pix_key: "novo@pix.com", pix_key_type: "email" } } }

      it "rejects finance.view alone, so a viewer cannot redirect payouts" do
        authenticate(employee_with_finance)
        put :update, params: payload
        expect(response).to have_http_status(:forbidden)
        expect(shop.reload.shop_reseller_config&.pix_key).not_to eq("novo@pix.com")
      end

      it "allows the owner" do
        authenticate(owner)
        put :update, params: payload
        expect(response).to have_http_status(:ok)
        expect(shop.reload.shop_reseller_config.pix_key).to eq("novo@pix.com")
      end
    end
  end
end
