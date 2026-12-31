require "rails_helper"

RSpec.describe Customers::SessionsController, type: :controller do
  let!(:shop) { create(:shop, approved: true) }

  describe "POST #register" do
    let(:valid_params) do
      {
        customer: {
          name: "John Doe",
          email: "johndoe@example.com",
          cellphone: "11999999999",
          password: "password123"
        }
      }
    end

    context "with valid params" do
      it "never returns the password hash" do
        post :register, params: valid_params

        customer = JSON.parse(response.body)["customer"]
        expect(customer.keys).not_to include("password_digest")
        expect(customer).to include("email" => "johndoe@example.com", "cellphone" => "11999999999")
      end

      it "stores the masked phone typed on the site as digits" do
        post :register, params: { customer: valid_params[:customer].merge(cellphone: "11 99999-9999") }

        expect(JSON.parse(response.body)["customer"]["cellphone"]).to eq("11999999999")
      end

      it "creates a customer and returns token" do
        post :register, params: valid_params
        expect(response).to have_http_status(:created)
        body = JSON.parse(response.body)
        expect(body["token"]).to be_present
        expect(body["customer"]).to be_present
      end
    end

    context "with duplicate email" do
      before { create(:customer, email: "johndoe@example.com") }

      it "returns 422 with error" do
        post :register, params: valid_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end

    context "with missing required fields" do
      it "returns 422 with error" do
        post :register, params: { customer: { email: "", name: "", password: "" } }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end
  end

  describe "POST #login" do
    let!(:customer) { create(:customer, email: "customer@example.com", password: "password123", blocked: false) }

    context "when credentials are valid" do
      it "returns token and customer data" do
        post :login, params: { customer: { email: "customer@example.com", password: "password123" } }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["token"]).to be_present
        expect(body["customer"]).to be_present
      end
    end

    context "when customer does not exist" do
      it "returns 422 with error" do
        post :login, params: { customer: { email: "notfound@example.com", password: "password123" } }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end

    context "when password is incorrect" do
      it "returns 422 with error" do
        post :login, params: { customer: { email: "customer@example.com", password: "wrongpassword" } }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end

    context "when customer is blocked" do
      before { customer.update!(blocked: true) }

      it "returns 422 with error" do
        post :login, params: { customer: { email: "customer@example.com", password: "password123" } }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to include("bloqueada")
      end
    end
  end
end
