require "rails_helper"

RSpec.describe ShopDeliveryDistanceTier, type: :model do
  describe "associations" do
    it { should belong_to(:shop_delivery_config) }
  end

  describe "validations" do
    subject { build(:shop_delivery_distance_tier) }

    it { should validate_presence_of(:min_km) }
    it { should validate_presence_of(:amount) }
    it { should validate_numericality_of(:min_km).is_greater_than_or_equal_to(0) }
    it { should validate_numericality_of(:amount).is_greater_than_or_equal_to(0) }

    it "rejects a final distance below the initial one" do
      tier = build(:shop_delivery_distance_tier, min_km: 5, max_km: 3)

      expect(tier).not_to be_valid
      expect(tier.errors[:max_km]).to be_present
    end

    it "rejects tiers overlapping an existing one" do
      config = create(:shop_delivery_config)
      create(:shop_delivery_distance_tier, shop_delivery_config: config, min_km: 0, max_km: 3)

      tier = build(:shop_delivery_distance_tier, shop_delivery_config: config, min_km: 2, max_km: 5)

      expect(tier).not_to be_valid
      expect(tier.errors[:base]).to include("faixas de distância não podem se sobrepor")
    end

    it "allows an adjacent tier starting where the previous one ends" do
      config = create(:shop_delivery_config)
      create(:shop_delivery_distance_tier, shop_delivery_config: config, min_km: 0, max_km: 3)

      expect(build(:shop_delivery_distance_tier, shop_delivery_config: config, min_km: 3, max_km: 5)).to be_valid
    end
  end

  describe "#covers?" do
    subject(:tier) { build(:shop_delivery_distance_tier, min_km: 3, max_km: 5) }

    it { expect(tier.covers?(3)).to be(true) }
    it { expect(tier.covers?(4.7)).to be(true) }
    it { expect(tier.covers?(5)).to be(false) }
    it { expect(tier.covers?(2.99)).to be(false) }

    it "has no upper bound when max_km is nil" do
      expect(build(:shop_delivery_distance_tier, min_km: 10, max_km: nil).covers?(999)).to be(true)
    end
  end
end
