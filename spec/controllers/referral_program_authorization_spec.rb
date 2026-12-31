require "rails_helper"

# Na arquitetura Multiloja V1, cobrança e programa de indicações pertencem ao grupo e são exclusivos do Master (owner).
RSpec.shared_examples "master gated" do |action, params = {}|
  it "rejects employees without finance.view" do
    authenticate(employee_without_finance)
    get action, params: params
    expect(response).to have_http_status(:forbidden)
    expect(JSON.parse(response.body)["code"]).to eq("PERMISSION_DENIED")
  end

  it "rejects employees even with finance.view" do
    authenticate(employee_with_finance)
    get action, params: params
    expect(response).to have_http_status(:forbidden)
    expect(JSON.parse(response.body)["code"]).to eq("PERMISSION_DENIED")
  end

  it "rejects managers" do
    authenticate(manager)
    get action, params: params
    expect(response).to have_http_status(:forbidden)
    expect(JSON.parse(response.body)["code"]).to eq("PERMISSION_DENIED")
  end

  it "allows the master owner" do
    authenticate(owner)
    get action, params: params
    expect(response).to have_http_status(:ok)
  end
end

RSpec.describe "Referral program authorization", type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:owner) { create(:user, shop: shop, role: :owner) }
  let(:manager) { create(:user, shop: shop, role: :manager) }
  let(:employee_without_finance) { create(:user, shop: shop, role: :employee, permissions: [ "app.access", "orders.view" ]) }
  let(:employee_with_finance) { create(:user, shop: shop, role: :employee, permissions: [ "app.access", "finance.view" ]) }

  def authenticate(user)
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
  end

  describe ReferralsController, type: :controller do
    include_examples "master gated", :index
  end

  describe CommissionsController, type: :controller do
    include_examples "master gated", :index
    include_examples "master gated", :summary
  end

  describe CommissionPayoutsController, type: :controller do
    include_examples "master gated", :index
  end

  describe ShopResellerConfigsController, type: :controller do
    include_examples "master gated", :show

    describe "PUT #update" do
      let(:payload) { { shop_reseller_config: { pix_key: "novo@pix.com", pix_key_type: "email" } } }

      it "rejects employee and manager so non-masters cannot redirect payouts" do
        [ employee_with_finance, manager ].each do |non_master|
          authenticate(non_master)
          put :update, params: payload
          expect(response).to have_http_status(:forbidden)
        end
        expect(shop.group.reload.shop_reseller_config&.pix_key).not_to eq("novo@pix.com")
      end

      it "allows the master owner" do
        authenticate(owner)
        put :update, params: payload
        expect(response).to have_http_status(:ok)
        expect(shop.group.reload.shop_reseller_config.pix_key).to eq("novo@pix.com")
      end
    end
  end
end
