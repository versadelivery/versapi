require "rails_helper"

RSpec.describe ShopDeliveryConfig, type: :model do
  let(:shop) { create(:shop) }

  describe "associations" do
    it { should belong_to(:shop) }
    it { should have_many(:shop_delivery_neighborhoods).dependent(:destroy) }
  end

  describe "enum delivery_fee_kind" do
    it "accepts per_km as a valid value" do
      config = shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
      expect(config.per_km?).to be true
    end
  end

  describe "validations for per_km" do
    it "requires price_per_km" do
      config = shop.build_shop_delivery_config(delivery_fee_kind: :per_km, base_fee: 5.0)
      expect(config).not_to be_valid
      expect(config.errors[:price_per_km]).to be_present
    end

    it "requires base_fee" do
      config = shop.build_shop_delivery_config(delivery_fee_kind: :per_km, price_per_km: 2.0)
      expect(config).not_to be_valid
      expect(config.errors[:base_fee]).to be_present
    end

    it "rejects negative price_per_km" do
      config = shop.build_shop_delivery_config(delivery_fee_kind: :per_km, price_per_km: -1, base_fee: 5.0)
      expect(config).not_to be_valid
    end

    it "does not require price_per_km/base_fee for other kinds" do
      config = shop.build_shop_delivery_config(delivery_fee_kind: :fixed, amount: 5.0)
      expect(config).to be_valid
    end

    it "allows max_delivery_distance_km to be blank (unlimited)" do
      config = shop.build_shop_delivery_config(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0, max_delivery_distance_km: nil)
      expect(config).to be_valid
    end

    it "rejects a zero max_delivery_distance_km" do
      config = shop.build_shop_delivery_config(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0, max_delivery_distance_km: 0)
      expect(config).not_to be_valid
    end
  end

  describe "#delivery_fee_by_distance?" do
    it "returns true only for per_km" do
      per_km_config = shop.build_shop_delivery_config(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
      fixed_config = build(:shop).build_shop_delivery_config(delivery_fee_kind: :fixed, amount: 5.0)

      expect(per_km_config.delivery_fee_by_distance?).to be true
      expect(fixed_config.delivery_fee_by_distance?).to be false
    end
  end
end
