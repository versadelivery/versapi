require "rails_helper"

RSpec.describe ShopDeliveryConfigs::Interactors::Update do
  let(:shop) { create(:shop) }
  let!(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :to_be_agreed) }
  let(:geocoding_client) { instance_double(Geocoding::Client) }

  before do
    allow(Geocoding::Client).to receive(:new).and_return(geocoding_client)
    allow(geocoding_client).to receive(:geocode)
  end

  describe "#call" do
    context "when switching to per_km and the shop has no coordinates yet" do
      before do
        shop.update!(address: "Avenida Paulista, 1000, São Paulo")
        allow(geocoding_client).to receive(:geocode).and_return(latitude: -23.5648, longitude: -46.6519)
      end

      subject(:service) do
        described_class.call(params: { delivery_fee_kind: "per_km", price_per_km: 2.0, base_fee: 5.0 }, shop: shop)
      end

      it "geocodes and persists the shop's coordinates" do
        expect(service.success?).to be true
        expect(shop.reload.latitude).to eq(-23.5648)
        expect(shop.reload.longitude).to eq(-46.6519)
      end

      it "updates the delivery config" do
        expect(service.shop_delivery_config.reload.delivery_fee_kind).to eq("per_km")
      end
    end

    context "when switching to per_km but the shop has no address on file" do
      subject(:service) do
        described_class.call(params: { delivery_fee_kind: "per_km", price_per_km: 2.0, base_fee: 5.0 }, shop: shop)
      end

      it "fails with a friendly error and does not touch the config" do
        expect(service.success?).to be false
        expect(service.error).to eq(described_class::GEOCODE_ERROR)
        expect(delivery_config.reload.delivery_fee_kind).to eq("to_be_agreed")
      end
    end

    context "when switching to per_km but geocoding fails" do
      before do
        shop.update!(address: "endereço qualquer")
        allow(geocoding_client).to receive(:geocode).and_return(nil)
      end

      subject(:service) do
        described_class.call(params: { delivery_fee_kind: "per_km", price_per_km: 2.0, base_fee: 5.0 }, shop: shop)
      end

      it "fails with a friendly error" do
        expect(service.success?).to be false
        expect(service.error).to eq(described_class::GEOCODE_ERROR)
      end
    end

    context "when the shop already has coordinates" do
      before { shop.update!(address: "Avenida Paulista, 1000", latitude: -23.5648, longitude: -46.6519) }

      subject(:service) do
        described_class.call(params: { delivery_fee_kind: "per_km", price_per_km: 2.0, base_fee: 5.0 }, shop: shop)
      end

      it "does not call the geocoding client again" do
        service
        expect(geocoding_client).not_to have_received(:geocode)
      end
    end

    context "when switching to a mode other than per_km" do
      subject(:service) do
        described_class.call(params: { delivery_fee_kind: "fixed", amount: 7.5 }, shop: shop)
      end

      it "does not call the geocoding client" do
        service
        expect(geocoding_client).not_to have_received(:geocode)
      end

      it "succeeds" do
        expect(service.success?).to be true
      end
    end
  end
end
