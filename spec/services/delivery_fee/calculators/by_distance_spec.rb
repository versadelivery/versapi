require "rails_helper"

RSpec.describe DeliveryFee::Calculators::ByDistance do
  let(:origin) { { latitude: -23.5505, longitude: -46.6333 } }
  let(:destination) { { latitude: -23.56, longitude: -46.64 } }

  describe "#call" do
    context "with a basic fee configuration" do
      let(:config) { ShopDeliveryConfig.new(price_per_km: 2.0, base_fee: 5.0) }

      subject(:result) do
        described_class.call(shop_delivery_config: config, origin: origin, destination: destination, order_total: 0)
      end

      it "computes fee as base_fee + distance_km * price_per_km, rounded to 2 decimals" do
        expected_distance = Geocoding::Haversine.distance_km(-23.5505, -46.6333, -23.56, -46.64).round(2)
        expect(result[:distance_km]).to eq(expected_distance)
        expect(result[:fee]).to eq((5.0 + expected_distance * 2.0).round(2))
      end

      it "is deliverable when there is no max_delivery_distance_km configured" do
        expect(result[:deliverable]).to be true
      end
    end

    context "when the distance exceeds max_delivery_distance_km" do
      let(:config) { ShopDeliveryConfig.new(price_per_km: 2.0, base_fee: 5.0, max_delivery_distance_km: 0.1) }

      subject(:result) do
        described_class.call(shop_delivery_config: config, origin: origin, destination: destination, order_total: 0)
      end

      it "is not deliverable" do
        expect(result[:deliverable]).to be false
      end
    end

    context "when the distance is exactly at max_delivery_distance_km" do
      let(:config) { ShopDeliveryConfig.new(price_per_km: 2.0, base_fee: 5.0, max_delivery_distance_km: 5.0) }

      subject(:result) do
        described_class.call(shop_delivery_config: config, origin: origin, destination: origin, order_total: 0)
      end

      it "is deliverable (boundary is inclusive) since distance to itself is 0" do
        expect(result[:distance_km]).to eq(0.0)
        expect(result[:deliverable]).to be true
      end
    end

    context "when order_total meets the free-delivery threshold" do
      let(:config) { ShopDeliveryConfig.new(price_per_km: 2.0, base_fee: 5.0, min_value_free_delivery: 50.0) }

      subject(:result) do
        described_class.call(shop_delivery_config: config, origin: origin, destination: destination, order_total: 60.0)
      end

      it "returns a fee of 0" do
        expect(result[:fee]).to eq(0)
      end
    end

    context "when order_total is below the free-delivery threshold" do
      let(:config) { ShopDeliveryConfig.new(price_per_km: 2.0, base_fee: 5.0, min_value_free_delivery: 50.0) }

      subject(:result) do
        described_class.call(shop_delivery_config: config, origin: origin, destination: destination, order_total: 10.0)
      end

      it "charges the normal fee" do
        expect(result[:fee]).to be > 0
      end
    end
  end
end
