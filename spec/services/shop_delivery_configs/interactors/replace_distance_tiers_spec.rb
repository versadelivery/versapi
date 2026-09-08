require "rails_helper"

RSpec.describe ShopDeliveryConfigs::Interactors::ReplaceDistanceTiers do
  let(:config) { create(:shop_delivery_config) }

  subject(:result) { described_class.call(shop_delivery_config: config, distance_tiers: distance_tiers) }

  context "with a contiguous sequence" do
    let(:distance_tiers) do
      [
        { min_km: 3, max_km: 5, amount: 8 },
        { min_km: 0, max_km: 3, amount: 5 },
        { min_km: 5, max_km: nil, amount: 12 }
      ]
    end

    it "persists the tiers ordered by distance" do
      expect(result).to be_success
      expect(config.shop_delivery_distance_tiers.ordered.map(&:min_km)).to eq([ 0, 3, 5 ])
    end

    it "replaces previously saved tiers" do
      create(:shop_delivery_distance_tier, shop_delivery_config: config, min_km: 0, max_km: 99, amount: 1)

      expect(result).to be_success
      expect(config.shop_delivery_distance_tiers.reload.count).to eq(3)
    end
  end

  context "when the sequence does not start at zero" do
    let(:distance_tiers) { [ { min_km: 1, max_km: nil, amount: 5 } ] }

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("começar em 0 km")
    end
  end

  context "when there is a gap between tiers" do
    let(:distance_tiers) do
      [
        { min_km: 0, max_km: 3, amount: 5 },
        { min_km: 4, max_km: nil, amount: 8 }
      ]
    end

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("contínuas")
    end
  end

  context "when tiers overlap" do
    let(:distance_tiers) do
      [
        { min_km: 0, max_km: 4, amount: 5 },
        { min_km: 3, max_km: nil, amount: 8 }
      ]
    end

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("contínuas")
    end
  end

  context "when a tier has a negative amount" do
    let(:distance_tiers) { [ { min_km: 0, max_km: nil, amount: -1 } ] }

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("negativos")
    end
  end

  context "when an intermediate tier has no upper bound" do
    let(:distance_tiers) do
      [
        { min_km: 0, max_km: nil, amount: 5 },
        { min_km: 3, max_km: 5, amount: 8 }
      ]
    end

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("última faixa")
    end
  end

  context "when the list is empty" do
    let(:distance_tiers) { [] }

    it "fails" do
      expect(result).to be_failure
      expect(result.error).to include("ao menos uma faixa")
    end
  end

  context "when tiers are not sent" do
    let(:distance_tiers) { nil }

    it "keeps the existing configuration untouched" do
      expect(result).to be_success
    end

    it "fails when the shop charges by km and has no tiers" do
      config.update!(delivery_fee_kind: :per_km, latitude: -3.68, longitude: -39.58)

      expect(result).to be_failure
      expect(result.error).to include("ao menos uma faixa")
    end
  end
end
