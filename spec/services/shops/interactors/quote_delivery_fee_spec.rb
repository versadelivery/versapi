require "rails_helper"

RSpec.describe Shops::Interactors::QuoteDeliveryFee do
  let(:shop) { create(:shop, latitude: -23.5505, longitude: -46.6333) }
  let(:geocoding_client) { instance_double(Geocoding::Client) }

  before do
    shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
    allow(Geocoding::Client).to receive(:new).and_return(geocoding_client)
    allow(geocoding_client).to receive(:geocode)
    allow(geocoding_client).to receive(:reverse_geocode)
    allow(Rails.cache).to receive(:exist?).and_return(false)
    allow(Rails.cache).to receive(:write)
  end

  describe "#call" do
    context "when everything is valid and geocoding succeeds" do
      before { allow(geocoding_client).to receive(:geocode).and_return(latitude: -23.56, longitude: -46.64) }

      subject(:service) do
        described_class.call(shop: shop, address_text: "Rua X, 1", order_total: 0, request_ip: "1.2.3.4")
      end

      it "returns the delivery fee, distance and deliverable status" do
        expect(service.success?).to be true
        expect(service.delivery_fee).to be > 0
        expect(service.distance_km).to be > 0
        expect(service.deliverable).to be true
        expect(service.latitude).to eq(-23.56)
        expect(service.longitude).to eq(-46.64)
      end

      it "does not reverse-geocode, since the address text is already what the customer typed" do
        expect(service.resolved_address).to be_nil
        expect(geocoding_client).not_to have_received(:reverse_geocode)
      end
    end

    context "when the customer already confirmed coordinates on the map (dragged pin)" do
      before { allow(geocoding_client).to receive(:reverse_geocode).and_return("Rua das Flores, 123 - Centro") }

      subject(:service) do
        described_class.call(shop: shop, latitude: -23.561, longitude: -46.641, order_total: 0, request_ip: "1.2.3.4")
      end

      it "uses the confirmed coordinates without geocoding" do
        expect(service.success?).to be true
        expect(service.latitude).to eq(-23.561)
        expect(service.longitude).to eq(-46.641)
        expect(geocoding_client).not_to have_received(:geocode)
      end

      it "reverse-geocodes the pin so the address field can be synced with where it was dropped" do
        expect(service.resolved_address).to eq("Rua das Flores, 123 - Centro")
        expect(geocoding_client).to have_received(:reverse_geocode).with(-23.561, -46.641)
      end
    end

    context "when the shop is not configured for per_km" do
      before { shop.shop_delivery_config.update!(delivery_fee_kind: :fixed, amount: 5.0) }

      subject(:service) do
        described_class.call(shop: shop, address_text: "Rua X, 1", order_total: 0, request_ip: "1.2.3.4")
      end

      it "fails" do
        expect(service.success?).to be false
      end
    end

    context "when the shop has no coordinates" do
      let(:shop) { create(:shop, latitude: nil, longitude: nil) }

      subject(:service) do
        described_class.call(shop: shop, address_text: "Rua X, 1", order_total: 0, request_ip: "1.2.3.4")
      end

      it "fails" do
        expect(service.success?).to be false
      end
    end

    context "when address_text is blank" do
      subject(:service) do
        described_class.call(shop: shop, address_text: "", order_total: 0, request_ip: "1.2.3.4")
      end

      it "fails" do
        expect(service.success?).to be false
      end
    end

    context "when address_text is too short" do
      subject(:service) do
        described_class.call(shop: shop, address_text: "teste", order_total: 0, request_ip: "1.2.3.4")
      end

      it "fails without calling the geocoding client" do
        expect(service.success?).to be false
        expect(geocoding_client).not_to have_received(:geocode)
      end
    end

    context "when geocoding fails" do
      before { allow(geocoding_client).to receive(:geocode).and_return(nil) }

      subject(:service) do
        described_class.call(shop: shop, address_text: "endereço inexistente", order_total: 0, request_ip: "1.2.3.4")
      end

      it "fails with a friendly error" do
        expect(service.success?).to be false
        expect(service.error).to include("localizar")
      end
    end

    context "when throttled" do
      before { allow(Rails.cache).to receive(:exist?).and_return(true) }

      subject(:service) do
        described_class.call(shop: shop, address_text: "Rua X, 1", order_total: 0, request_ip: "1.2.3.4")
      end

      it "fails without calling the geocoding client" do
        expect(service.success?).to be false
        expect(geocoding_client).not_to have_received(:geocode)
      end
    end
  end
end
