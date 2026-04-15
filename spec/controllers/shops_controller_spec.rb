require "rails_helper"

RSpec.describe ShopsController, type: :controller do
  describe "POST #create" do
    let(:valid_params) do
      {
        shop: {
          name: "My Shop",
          cellphone: "(11) 99999-9999"
        },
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

    context "when params are valid" do
      it "creates a shop and returns token" do
        expect {
          post :create, params: valid_params
        }.to change(Shop, :count).by(1)
        .and change(User, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)).to include("token")
      end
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
end
