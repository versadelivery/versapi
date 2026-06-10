require "rails_helper"

RSpec.describe Orders::Organizers::Update do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, status: :received) }

  describe "#call" do
    context "when order is found and update is valid" do
      subject(:result) do
        described_class.call(
          order_id: order.id,
          params: { status: "accepted" }
        )
      end

      it "succeeds" do
        expect(result.success?).to be true
      end

      it "updates the order status" do
        result
        expect(order.reload.status).to eq("accepted")
      end

      it "sets the order on context" do
        expect(result.order).to be_a(Order)
        expect(result.order.id).to eq(order.id)
      end
    end

    context "when order is not found" do
      subject(:result) do
        described_class.call(
          order_id: 999999,
          params: { status: "accepted" }
        )
      end

      it "fails" do
        expect(result.failure?).to be true
      end

      it "sets an error" do
        expect(result.message).to be_present
      end
    end

    context "when updating payment method" do
      subject(:result) do
        described_class.call(
          order_id: order.id,
          params: { payment_method: "credit" }
        )
      end

      it "succeeds" do
        expect(result.success?).to be true
      end

      it "updates the payment_method" do
        result
        expect(order.reload.payment_method).to eq("credit")
      end
    end
  end
end
