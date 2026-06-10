require "rails_helper"

RSpec.describe OrderReviews::Interactors::Create do
  let(:shop) { create(:shop) }
  let(:customer) { create(:customer) }
  let(:order) { create(:order, shop: shop, customer: customer, status: :delivered) }

  describe "#call" do
    subject(:service) do
      described_class.call(
        order_id: order.id,
        rating: 5,
        comment: "Excelente!"
      )
    end

    context "when order is delivered and not yet reviewed" do
      it "creates a review" do
        expect { service }.to change(OrderReview, :count).by(1)
        expect(service.success?).to be true
        expect(service.order_review.rating).to eq(5)
        expect(service.order_review.comment).to eq("Excelente!")
      end
    end

    context "when order does not exist" do
      subject(:service) { described_class.call(order_id: 999999, rating: 5, comment: "test") }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Pedido não encontrado")
      end
    end

    context "when order is not delivered" do
      before { order.update!(status: :received) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Pedido ainda não foi entregue")
      end
    end

    context "when order is already reviewed" do
      before { create(:order_review, order: order, shop: shop) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Pedido já foi avaliado")
      end
    end
  end
end
