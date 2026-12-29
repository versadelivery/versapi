require "rails_helper"

RSpec.describe DeliveryFees::Interactors::CalculateByKm do
  let(:shop) { create(:shop) }
  let(:config) { create(:shop_delivery_config, :per_km, shop: shop) }
  let(:destination) { [ -3.69, -39.59 ] }
  let(:provider) { instance_double(Geo::Providers::Geoapify) }

  before do
    allow(Geo::Provider).to receive(:current).and_return(provider)
    allow(provider).to receive(:route).and_return(Geo::Route.new(distance_km: 4.7, duration_minutes: 12))
  end

  subject(:result) { described_class.call(shop_delivery_config: config, destination: destination) }

  it "resolves the tier matching the routed distance" do
    expect(result).to be_success
    expect(result.distance_km).to eq(4.7)
    expect(result.duration_minutes).to eq(12)
    expect(result.amount).to eq(8)
  end

  it "routes from the configured store coordinates" do
    result

    expect(provider).to have_received(:route).with(origin: [ config.latitude.to_f, config.longitude.to_f ], destination: destination)
  end

  context "when the distance falls exactly on a tier boundary" do
    before { allow(provider).to receive(:route).and_return(Geo::Route.new(distance_km: 3.0, duration_minutes: 8)) }

    it "assigns it to the upper tier" do
      expect(result.amount).to eq(8)
    end
  end

  context "when the shop limits its delivery range" do
    before { config.update!(max_delivery_distance_km: 4) }

    it "fails with an out of range message" do
      expect(result).to be_failure
      expect(result.error).to include("fora da área de entrega")
    end
  end

  context "when no tier covers the distance" do
    before do
      config.shop_delivery_distance_tiers.destroy_all
      config.shop_delivery_distance_tiers.create!(min_km: 0, max_km: 3, amount: 5)
    end

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("fora da área de entrega")
    end
  end

  context "when the order reaches the free delivery threshold" do
    before { config.update!(min_value_free_delivery: 60) }

    subject(:result) do
      described_class.call(shop_delivery_config: config, destination: destination, items_total: 80)
    end

    it "zeroes the fee" do
      expect(result.amount).to eq(0)
      expect(result.free_delivery_reason).to eq("threshold")
    end
  end

  context "when a catalog item grants free delivery within max_distance" do
    let(:group) { create(:catalog_group, shop: shop) }
    let(:pizza) do
      create(
        :catalog_item,
        catalog_group: group,
        name: "Pizza Calabresa",
        free_delivery_enabled: true,
        free_delivery_scope: :max_distance,
        free_delivery_max_distance_km: 5.0
      )
    end

    subject(:result) do
      described_class.call(
        shop_delivery_config: config,
        destination: destination,
        items_total: 40,
        catalog_items: [ pizza ]
      )
    end

    it "zeroes the fee and reports item reason" do
      expect(result.amount).to eq(0)
      expect(result.free_delivery_reason).to eq("item")
      expect(result.free_delivery_item_name).to eq("Pizza Calabresa")
    end
  end

  context "when the shop has no coordinates" do
    let(:config) { create(:shop_delivery_config, shop: shop) }

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("não utiliza taxa por quilometragem")
    end
  end

  context "when the routing provider fails" do
    before { allow(provider).to receive(:route).and_raise(Geo::Providers::Error, "Serviço indisponível") }

    it "estimates 1.3 times the straight line instead of blocking the order" do
      expect(result).to be_success
      expect(result.estimated).to be(true)
      expect(result.duration_minutes).to be_nil
      expect(result.distance_km).to eq((Geo::Coordinates.straight_line_km(config.coordinates, destination) * 1.3).round(2))
    end
  end
end
