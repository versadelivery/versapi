require "rails_helper"

RSpec.describe ShopsController, type: :controller do
  describe "POST #create" do
    let(:valid_params) do
      {
        shop: {
          name: "My Shop",
          cellphone: "(11) 99999-9999",
          address_street: "Rua Major Joaquim Alexandre",
          address_number: "120",
          address_neighborhood: "Centro",
          address_city: "Itapajé",
          address_state: "CE"
        },
        shop_location: { latitude: "-3.6841324", longitude: "-39.5851265", address: "Rua Major Joaquim Alexandre, 120, Itapajé" },
        shop_user: {
          name: "John Doe",
          email: "john@example.com",
          password: "password123"
        },
        shop_billing_config: {
          document: "11.222.333/0001-81",
          billing_email: "billing@example.com"
        }
      }
    end

    context "store address" do
      it "saves the structured address, the full address text and the pin as the delivery location" do
        post :create, params: valid_params

        expect(response).to have_http_status(:created), response.body
        shop = Shop.find_by!(name: "My Shop")
        expect(shop.attributes.values_at("address_street", "address_number", "address_neighborhood", "address_city"))
          .to eq([ "Rua Major Joaquim Alexandre", "120", "Centro", "Itapajé" ])
        expect(shop.address).to eq("Rua Major Joaquim Alexandre, 120 - Centro, Itapajé/CE")

        config = shop.shop_delivery_config
        expect(config.latitude.to_f).to eq(-3.6841324)
        expect(config.longitude.to_f).to eq(-39.5851265)
        expect(config.location_address).to eq("Rua Major Joaquim Alexandre, 120, Itapajé")
      end

      it "registers without a pin, leaving the delivery location empty" do
        post :create, params: valid_params.except(:shop_location)

        expect(response).to have_http_status(:created), response.body
        expect(Shop.find_by!(name: "My Shop").shop_delivery_config.coordinates).to be_nil
      end

      it "refuses a registration without street and number, saying which fields are missing" do
        params = valid_params.deep_dup
        params[:shop].delete(:address_street)
        params[:shop][:address_number] = ""

        expect { post :create, params: params }.not_to change(Shop, :count)

        expect(response).to have_http_status(:unprocessable_entity)
        error = JSON.parse(response.body)["error"]
        expect(error).to include("Rua é obrigatória")
        expect(error).to include("Número é obrigatório")
      end

      it "ignores a malformed shop_location (null or scalar) instead of failing with a 500" do
        [ nil, "abc" ].each do |bad|
          post :create, params: valid_params.deep_dup.merge(shop_location: bad), as: :json
          expect(response).to have_http_status(:created), response.body
          Shop.find_by!(name: "My Shop").destroy
        end
      end

      it "refuses an invalid pin" do
        params = valid_params.deep_dup
        params[:shop_location][:latitude] = "123"

        expect { post :create, params: params }.not_to change(Shop, :count)
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context "when params are valid" do
      it "creates a shop and returns token" do
        expect {
          post :create, params: valid_params
        }.to change(Shop, :count).by(1)
        .and change(User, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)).to include("token")
      end

      it "accepts CPF as billing document" do
        params = valid_params.deep_dup
        params[:shop_billing_config][:document] = "529.982.247-25"
        params[:shop_user][:email] = "cpf-owner@example.com"
        params[:shop][:name] = "CPF Shop"
        params[:shop][:cellphone] = "(11) 98888-7777"

        post :create, params: params

        expect(response).to have_http_status(:created)
        expect(Shop.last.shop_billing_config.document).to eq("529.982.247-25")
      end
    end

    it "returns a stable field error for duplicate owner email without creating a shop" do
      create(:user, email: valid_params[:shop_user][:email])
      expect { post :create, params: valid_params }.not_to change(Shop, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)).to include("code" => "OWNER_EMAIL_TAKEN", "field" => "shop_user.email")
      expect(JSON.parse(response.body)).not_to have_key("token")
    end

    context "when shop params are invalid" do
      let(:invalid_params) do
        {
          shop: {
            name: "",
            cellphone: ""
          },
          shop_user: valid_params[:shop_user],
          shop_billing_config: valid_params[:shop_billing_config]
        }
      end

      it "returns error message" do
        post :create, params: invalid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error")
      end
    end

    context "when shop user params are invalid" do
      let(:invalid_params) do
        {
          shop: valid_params[:shop],
          shop_user: {
            name: "",
            email: "",
            password: ""
          },
          shop_billing_config: valid_params[:shop_billing_config]
        }
      end

      it "returns error message" do
        post :create, params: invalid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error")
      end
    end

    context "when shop params are missing" do
      let(:missing_params) do
        {
          shop_user: valid_params[:shop_user]
        }
      end

      it "raises ParameterMissing error" do
        expect {
          post :create, params: missing_params
        }.to raise_error(ActionController::ParameterMissing)
      end
    end

    context "when shop user params are missing" do
      let(:missing_params) do
        {
          shop: valid_params[:shop]
        }
      end

      it "raises ParameterMissing error" do
        expect {
          post :create, params: missing_params
        }.to raise_error(ActionController::ParameterMissing)
      end
    end
  end

  describe "PUT #update barcode reader settings" do
    let(:shop) { create(:shop, approved: true) }
    let(:user) { create(:user, shop: shop) }

    before { request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}" }

    def attributes
      JSON.parse(response.body).dig("data", "attributes")
    end

    it "saves both settings and returns them" do
      put :update, params: { shop: { barcode_not_found_action: "quick_create", scale_label_mode: "total" } }

      expect(response).to have_http_status(:ok)
      expect(attributes).to include("barcode_not_found_action" => "quick_create", "scale_label_mode" => "total")
      expect(shop.reload).to have_attributes(barcode_not_found_action: "quick_create", scale_label_mode: "total")
    end

    it "changes one setting without touching the other" do
      shop.update!(scale_label_mode: :total)

      put :update, params: { shop: { barcode_not_found_action: "quick_create" } }

      expect(shop.reload).to have_attributes(barcode_not_found_action: "quick_create", scale_label_mode: "total")
    end

    it "refuses an unknown value with 422" do
      put :update, params: { shop: { scale_label_mode: "price" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(shop.reload.scale_label_mode).to eq("weight")
    end
  end
end
