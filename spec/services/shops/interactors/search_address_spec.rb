require "rails_helper"

RSpec.describe Shops::Interactors::SearchAddress do
  let(:shop) { create(:shop, latitude: -23.5505, longitude: -46.6333) }
  let(:geocoding_client) { instance_double(Geocoding::Client) }

  before do
    shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
    allow(Geocoding::Client).to receive(:new).and_return(geocoding_client)
  end

  describe "#call" do
    context "when the query is long enough" do
      before do
        allow(geocoding_client).to receive(:search).and_return(
          [
            { label: "Rua das Flores, 123 - Centro", latitude: -23.56, longitude: -46.64 },
            { label: "Rua das Flores, 456 - Vila Nova", latitude: -23.57, longitude: -46.65 }
          ]
        )
      end

      subject(:service) { described_class.call(shop: shop, query: "Rua das Flores") }

      it "returns the suggestions from the geocoding client" do
        expect(service.success?).to be true
        expect(service.suggestions.size).to eq(2)
        expect(service.suggestions.first[:label]).to eq("Rua das Flores, 123 - Centro")
      end

      it "biases the search around the shop's own coordinates" do
        service
        expect(geocoding_client).to have_received(:search).with(
          "Rua das Flores", near: { latitude: -23.5505, longitude: -46.6333 }, limit: 5
        )
      end
    end

    context "when a city/state is given (customer already entered a CEP)" do
      before { allow(geocoding_client).to receive(:search).and_return([]) }

      subject(:service) { described_class.call(shop: shop, query: "Rua das Flores", city: "Itapajé", state: "CE") }

      it "appends the city/state to the search text so results stay within that city" do
        service
        expect(geocoding_client).to have_received(:search).with(
          "Rua das Flores, Itapajé - CE", near: { latitude: -23.5505, longitude: -46.6333 }, limit: 5
        )
      end
    end

    context "when the query is too short" do
      before { allow(geocoding_client).to receive(:search) }

      subject(:service) { described_class.call(shop: shop, query: "Rua") }

      it "returns an empty list without calling the geocoding client" do
        expect(service.success?).to be true
        expect(service.suggestions).to eq([])
        expect(geocoding_client).not_to have_received(:search)
      end
    end

    context "when the shop is not configured for per_km" do
      before { shop.shop_delivery_config.update!(delivery_fee_kind: :fixed, amount: 5.0) }

      subject(:service) { described_class.call(shop: shop, query: "Rua das Flores") }

      it "fails" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
