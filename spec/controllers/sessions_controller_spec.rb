require "rails_helper"

RSpec.describe SessionsController, type: :controller do
  let(:shop) { create(:shop) }
  let(:shop_user) { create(:shop_user, shop: shop, email: "john@example.com", password: "password123") }
  let(:valid_params) { { email: "john@example.com", password: "password123" } }

  describe "POST #login" do
    context "when credentials are valid" do
      before { shop_user }

      it "returns user data and token" do
        post :login, params: valid_params

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to include(
          "data" => {
            "id" => shop_user.id.to_s,
            "type" => "shop_user",
            "attributes" => {
              "email" => "john@example.com",
              "name" => shop_user.name,
              "role" => shop_user.role,
              "shop" => {
                "data" => {
                  "id" => shop.id.to_s,
                  "type" => "shop",
                  "attributes" => {
                    "name" => shop.name,
                    "cellphone" => shop.cellphone
                  }
                }
              }
            }
          },
          "token" => be_present
        )
      end
    end

    context "when user does not exist" do
      it "returns error message" do
        post :login, params: valid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error" => "User not found")
      end
    end

    context "when password is incorrect" do
      before { shop_user }
      let(:invalid_params) { { email: "john@example.com", password: "wrong_password" } }

      it "returns error message" do
        post :login, params: invalid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error" => "Invalid password")
      end
    end
  end
end
