require "rails_helper"

RSpec.describe Orders::Interactors::CreateAddress do
  let(:shop) { create(:shop) }
  let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 5.0) }

  describe "#call" do
    context "when order is withdrawal (pickup)" do
      let(:order) { create(:order, shop: shop, withdrawal: true) }

      subject(:service) do
        described_class.call(
          order: order,
          shop: shop,
          params: { address: { address: "Rua A", neighborhood: "Centro" } }
        )
      end

      before { delivery_config }

      it "succeeds without creating an address" do
        expect(service.success?).to be true
        expect(OrderAddress.where(order: order).count).to eq(0)
      end
    end

    context "when delivery_fee is NOT by neighborhood" do
      let(:order) { create(:order, shop: shop, withdrawal: false) }

      before { delivery_config }

      subject(:service) do
        described_class.call(
          order: order,
          shop: shop,
          params: { address: { address: "Rua B", neighborhood: "Bairro X", complement: "Apt 10", reference: "Perto do mercado" } }
        )
      end

      it "creates an order address" do
        expect(service.success?).to be true
        expect(service.address).to be_a(OrderAddress)
        expect(service.address.address).to eq("Rua B")
        expect(service.address.neighborhood).to eq("Bairro X")
        expect(service.address.complement).to eq("Apt 10")
        expect(service.address.reference).to eq("Perto do mercado")
      end

      it "does not set shop_delivery_neighborhood_id" do
        service
        expect(service.address.shop_delivery_neighborhood_id).to be_nil
      end
    end

    context "when delivery_fee is by neighborhood" do
      let(:per_neighborhood_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 8.0) }
      let(:neighborhood) { per_neighborhood_config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 8.0) }
      let(:order) { create(:order, shop: shop, withdrawal: false) }

      before { neighborhood }

      context "when shop_delivery_neighborhood_id is provided" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Rua C", shop_delivery_neighborhood_id: neighborhood.id } }
          )
        end

        it "creates an address linked to the neighborhood" do
          expect(service.success?).to be true
          expect(service.address.shop_delivery_neighborhood_id).to eq(neighborhood.id)
          expect(service.address.neighborhood).to be_nil
        end
      end

      context "when shop_delivery_neighborhood_id is NOT provided" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Rua D", neighborhood: "Centro" } }
          )
        end

        it "fails with neighborhood not found error" do
          expect(service.success?).to be false
          expect(service.error).to include("not found")
        end
      end
    end

    context "when delivery_fee is by distance" do
      let(:per_km_config) do
        shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
      end
      let(:order) { create(:order, shop: shop, withdrawal: false) }
      let(:geocoding_client) { instance_double(Geocoding::Client) }

      before do
        shop.update!(latitude: -23.5505, longitude: -46.6333)
        per_km_config
        allow(Geocoding::Client).to receive(:new).and_return(geocoding_client)
        allow(geocoding_client).to receive(:geocode)
      end

      context "when geocoding succeeds" do
        before do
          allow(geocoding_client).to receive(:geocode).and_return(latitude: -23.56, longitude: -46.64)
        end

        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Rua das Flores, 123" } }
          )
        end

        it "creates an order address with the geocoded coordinates" do
          expect(service.success?).to be true
          expect(service.address.latitude).to eq(-23.56)
          expect(service.address.longitude).to eq(-46.64)
        end

        it "geocodes biased around the shop's own coordinates" do
          service
          expect(geocoding_client).to have_received(:geocode).with(
            "Rua das Flores, 123", near: { latitude: -23.5505, longitude: -46.6333 }
          )
        end
      end

      context "when the address text is too short" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "teste" } }
          )
        end

        it "fails without attempting to geocode" do
          expect(service.success?).to be false
          expect(service.error).to eq(described_class::TOO_SHORT_ERROR)
          expect(geocoding_client).not_to have_received(:geocode)
        end
      end

      context "when the address text is short but coordinates were already confirmed on the map" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "teste", latitude: -23.561, longitude: -46.641 } }
          )
        end

        it "succeeds, since a real location was already picked on the map" do
          expect(service.success?).to be true
          expect(service.address.latitude).to eq(-23.561)
        end
      end

      context "when the customer already confirmed coordinates on the map" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Rua das Flores, 123", latitude: -23.561, longitude: -46.641 } }
          )
        end

        it "uses the confirmed coordinates without geocoding" do
          expect(service.success?).to be true
          expect(service.address.latitude).to eq(-23.561)
          expect(service.address.longitude).to eq(-46.641)
          expect(geocoding_client).not_to have_received(:geocode)
        end
      end

      context "when geocoding fails" do
        before { allow(geocoding_client).to receive(:geocode).and_return(nil) }

        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Endereço inexistente" } }
          )
        end

        it "fails with a friendly error" do
          expect(service.success?).to be false
          expect(service.error).to eq(described_class::GEOCODE_ERROR)
          expect(OrderAddress.where(order: order).count).to eq(0)
        end
      end
    end
  end
end
