require "rails_helper"

RSpec.describe Orders::Interactors::Find do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop) }

  describe "#call" do
    context "when order exists" do
      subject(:service) { described_class.call(order_id: order.id) }

      it "sets order in context" do
        expect(service.success?).to be true
        expect(service.order).to eq(order)
      end
    end

    context "when order does not exist" do
      subject(:service) { described_class.call(order_id: 999999) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.message).to eq("Order not found")
      end
    end
  end
end
