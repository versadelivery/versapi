require "rails_helper"

RSpec.describe Customers::CepLookupController, type: :controller do
  describe "GET #show" do
    context "when the CEP is found" do
      before do
        allow(Geocoding::ViaCepClient).to receive(:new).and_return(
          instance_double(Geocoding::ViaCepClient, lookup: {
            address: "Rua das Flores", neighborhood: "Centro", city: "São Paulo", state: "SP"
          })
        )
      end

      it "returns 200 with the address" do
        get :show, params: { id: "01310100" }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["address"]).to eq("Rua das Flores")
        expect(body["neighborhood"]).to eq("Centro")
      end

      it "does not require authentication" do
        get :show, params: { id: "01310100" }
        expect(response).not_to have_http_status(:unauthorized)
      end
    end

    context "when the CEP is not found" do
      before do
        allow(Geocoding::ViaCepClient).to receive(:new).and_return(
          instance_double(Geocoding::ViaCepClient, lookup: nil)
        )
      end

      it "returns 404" do
        get :show, params: { id: "00000000" }
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
