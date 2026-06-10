require "rails_helper"

RSpec.describe Orders::Interactors::FindShop do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop exists" do
      subject(:service) { described_class.call(params: { shop_id: shop.id }) }

      it "sets shop in context" do
        expect(service.success?).to be true
        expect(service.shop).to eq(shop)
      end
    end

    context "when shop does not exist" do
      subject(:service) { described_class.call(params: { shop_id: 999999 }) }

      it "raises ActiveRecord::RecordNotFound" do
        expect { service }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
