require "rails_helper"

RSpec.describe Orders::Interactors::ValidateDeliveryArea do
  let(:shop) { create(:shop) }
  let!(:delivery_config) { create(:shop_delivery_config, :per_km, shop: shop) }
  let(:provider) { instance_double(Geo::Providers::Geoapify) }
  let(:address_params) { { address: "Rua A, 10", latitude: "-3.69", longitude: "-39.59" } }
  let(:params) { { withdrawal: false, address: address_params } }

  subject(:result) { described_class.call(shop: shop.reload, params: params) }

  before do
    allow(Geo::Provider).to receive(:current).and_return(provider)
    allow(provider).to receive(:route).and_return(Geo::Route.new(distance_km: 4.7, duration_minutes: 12))
  end

  it "stores the resolved route and tier in the context" do
    expect(result).to be_success
    expect(result.km_delivery).to eq(
      distance_km: 4.7, duration_minutes: 12, tier_amount: 8, free_delivery_minimum: nil, estimated: false
    )
  end

  context "when the address is outside the delivery range" do
    before { delivery_config.update!(max_delivery_distance_km: 3) }

    it "fails before any order is created" do
      expect { result }.not_to change(Order, :count)
      expect(result).to be_failure
      expect(result.error).to include("fora da área de entrega")
    end
  end

  context "when the customer did not confirm a location" do
    let(:address_params) { { address: "Rua A, 10" } }

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("Confirme a localização")
    end

    context "and the order comes from the PDV" do
      subject(:result) do
        described_class.call(shop: shop.reload, params: params, created_by_user_id: 1)
      end

      it "lets the shop user proceed without coordinates" do
        expect(result).to be_success
        expect(result.km_delivery).to be_nil
      end
    end
  end

  context "when the order is a pickup" do
    let(:params) { { withdrawal: true, address: {} } }

    it "skips the validation" do
      expect(result).to be_success
      expect(provider).not_to have_received(:route)
    end
  end

  context "when the shop does not charge by km" do
    let!(:delivery_config) { create(:shop_delivery_config, :fixed, shop: shop) }

    it "skips the validation" do
      expect(result).to be_success
      expect(provider).not_to have_received(:route)
    end
  end
end
