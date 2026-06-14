require "rails_helper"

RSpec.describe Orders::Organizers::Edit do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, status: :received) }

  describe "#call" do
    context "when order is not found" do
      subject(:result) do
        described_class.call(
          order_id: 999999,
          params: {}
        )
      end

      it "fails" do
        expect(result.failure?).to be true
      end
    end

    context "when order is found and no items to modify" do
      subject(:result) do
        described_class.call(
          order_id: order.id,
          params: { status: "accepted" }
        )
      end

      it "succeeds" do
        expect(result.success?).to be true
      end

      it "updates the order" do
        result
        expect(order.reload.status).to eq("accepted")
      end
    end
  end
end
