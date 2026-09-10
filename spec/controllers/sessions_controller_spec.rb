require "rails_helper"

RSpec.describe SessionsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop, email: "john@example.com", password: "password123") }
  let(:valid_params) { { email: "john@example.com", password: "password123" } }

  describe "POST #login" do
    context "when credentials are valid" do
      before { user }

      it "returns user data and token" do
        post :login, params: valid_params

        parsed_response = JSON.parse(response.body)

        expect(response).to have_http_status(:ok)
        expect(parsed_response["data"]).to include(
          "id" => user.id.to_s,
          "type" => "user",
          "attributes" => hash_including(
            "email" => "john@example.com",
            "name" => user.name,
            "role" => user.role,
            "permissions" => User::PERMISSION_KEYS,
            "permission_profile" => "gerente",
            "shop" => {
              "data" => {
                "id" => shop.id.to_s,
                "type" => "reduced_shop",
                "attributes" => hash_including(
                  "name" => shop.name,
                  "cellphone" => shop.cellphone,
                  "slug" => shop.slug
                )
              }
            }
          )
        )
        expect(parsed_response["token"]).to be_present
      end
    end

    context "when user does not exist" do
      it "returns error message" do
        post :login, params: valid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error" => "E-mail ou senha incorretos")
      end
    end

    context "when password is incorrect" do
      before { user }
      let(:invalid_params) { { email: "john@example.com", password: "wrong_password" } }

      it "returns error message" do
        post :login, params: invalid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error" => "E-mail ou senha incorretos")
      end
    end
  end
end
