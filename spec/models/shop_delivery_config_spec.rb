require "rails_helper"

RSpec.describe ShopDeliveryConfig, type: :model do
  describe "order type availability" do
    subject(:config) { build(:shop_delivery_config) }

    it "accepts delivery and pickup by default" do
      expect(config).to have_attributes(accepts_delivery: true, accepts_pickup: true)
      expect(config).to be_valid
    end

    it "allows turning delivery off while pickup stays on" do
      config.accepts_delivery = false

      expect(config).to be_valid
    end

    it "allows turning pickup off while delivery stays on" do
      config.accepts_pickup = false

      expect(config).to be_valid
    end

    it "rejects turning both off" do
      config.assign_attributes(accepts_delivery: false, accepts_pickup: false)

      expect(config).not_to be_valid
      expect(config.errors[:base]).to include("Deixe pelo menos uma opção ligada: entrega ou retirada")
    end

    it "rejects turning delivery off when pickup is already off in the database" do
      config = create(:shop_delivery_config, accepts_pickup: true)
      config.update_columns(accepts_pickup: false)

      expect(config.reload.update(accepts_delivery: false)).to be false
      expect(config.reload.accepts_delivery).to be true
    end

    it "does not block unrelated updates" do
      config = create(:shop_delivery_config)

      expect(config.update(minimum_order_value: 25)).to be true
    end
  end

  describe "delivery time" do
    it "defaults to 30..45 minutes" do
      expect(create(:shop_delivery_config)).to have_attributes(delivery_time_min: 30, delivery_time_max: 45)
    end

    it "accepts a valid range" do
      expect(create(:shop_delivery_config).update(delivery_time_min: 10, delivery_time_max: 20)).to be true
    end

    it "rejects max lower than min" do
      expect(create(:shop_delivery_config).update(delivery_time_min: 50, delivery_time_max: 40)).to be false
    end

    it "keeps the order-panel delivery timer in sync with the displayed max time" do
      config = create(:shop_delivery_config)
      config.update!(delivery_time_min: 10, delivery_time_max: 25)

      expect(config.shop.reload.estimated_delivery_time).to eq(25)
    end

    it "rejects zero" do
      expect(create(:shop_delivery_config).update(delivery_time_min: 0)).to be false
    end
  end
end
