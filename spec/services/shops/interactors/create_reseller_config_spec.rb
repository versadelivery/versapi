require "rails_helper"

RSpec.describe Shops::Interactors::CreateResellerConfig do
  let(:shop) { create(:shop) }

  describe "#call" do
    it "creates a shop_reseller_config for the shop" do
      expect {
        described_class.call(shop: shop)
      }.to change(ShopResellerConfig, :count).by(1)

      expect(shop.reload.shop_reseller_config).to be_present
    end
  end
end
