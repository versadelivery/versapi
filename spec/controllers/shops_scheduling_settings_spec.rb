require "rails_helper"

RSpec.describe ShopsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:owner) { create(:user, shop: shop) }

  def sign_in(user)
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
  end

  describe "PUT #update (scheduling settings)" do
    it "starts disabled for existing shops" do
      sign_in(owner)

      get :show

      attributes = JSON.parse(response.body)["data"]["attributes"]
      expect(attributes).to include("scheduling_mode" => "disabled", "scheduling_min_lead_minutes" => 30,
                                    "scheduling_max_days" => 7, "scheduling_slot_minutes" => 30)
    end

    it "saves the four options" do
      sign_in(owner)

      put :update, params: { shop: { scheduling_mode: "delivery_only", scheduling_min_lead_minutes: 60,
                                     scheduling_max_days: 30, scheduling_slot_minutes: 15 } }

      expect(response).to have_http_status(:ok)
      expect(shop.reload).to have_attributes(scheduling_mode: "delivery_only", scheduling_min_lead_minutes: 60,
                                             scheduling_max_days: 30, scheduling_slot_minutes: 15)
    end

    it "rejects values outside the limits" do
      sign_in(owner)

      put :update, params: { shop: { scheduling_max_days: 31 } }

      expect(response).not_to have_http_status(:ok)
      expect(shop.reload.scheduling_max_days).to eq(7)
    end

    it "is reserved for who can manage settings" do
      attendant = create(:user, shop: shop, role: :employee, permissions: %w[app.access orders.view orders.manage pdv.manage])
      sign_in(attendant)

      put :update, params: { shop: { scheduling_mode: "delivery_and_pickup" } }

      expect(response).to have_http_status(:forbidden)
      expect(shop.reload).to be_scheduling_disabled
    end
  end
end
