require "rails_helper"

RSpec.describe Orders::Interactors::ValidateOrderTypeAvailability do
  let(:shop) { create(:shop, approved: true) }
  let!(:config) { create(:shop_delivery_config, shop: shop) }

  def run(withdrawal:, created_by_user_id: nil)
    described_class.call(shop: shop, params: { withdrawal: withdrawal }, created_by_user_id: created_by_user_id)
  end

  context "when both are on" do
    it "accepts delivery and pickup" do
      expect(run(withdrawal: false)).to be_success
      expect(run(withdrawal: true)).to be_success
    end
  end

  context "when delivery is off" do
    before { config.update!(accepts_delivery: false) }

    it "refuses a delivery order" do
      result = run(withdrawal: false)

      expect(result).to be_failure
      expect(result.error).to eq("Esta loja não está aceitando entrega no momento.")
    end

    it "still accepts pickup" do
      expect(run(withdrawal: true)).to be_success
    end

    it "treats a missing withdrawal as delivery" do
      expect(described_class.call(shop: shop, params: {})).to be_failure
    end

    it "reads withdrawal sent as a string" do
      expect(run(withdrawal: "true")).to be_success
      expect(run(withdrawal: "false")).to be_failure
      expect(run(withdrawal: "0")).to be_failure
    end

    it "does not block an order launched by the staff" do
      expect(run(withdrawal: false, created_by_user_id: 42)).to be_success
    end
  end

  context "when pickup is off" do
    before { config.update!(accepts_pickup: false) }

    it "refuses a pickup order" do
      result = run(withdrawal: true)

      expect(result).to be_failure
      expect(result.error).to eq("Esta loja não está aceitando retirada no momento.")
    end

    it "still accepts delivery" do
      expect(run(withdrawal: false)).to be_success
    end

    it "does not block an order launched by the staff" do
      expect(run(withdrawal: true, created_by_user_id: 42)).to be_success
    end
  end

  context "when the order belongs to a table session" do
    it "is neither delivery nor pickup, so it is never blocked" do
      config.update!(accepts_pickup: false)

      result = described_class.call(shop: shop, params: { withdrawal: true, table_session_id: 7 })

      expect(result).to be_success
    end
  end

  context "when the shop has no delivery config" do
    it "accepts the order" do
      config.destroy!

      expect(run(withdrawal: false)).to be_success
    end
  end
end
