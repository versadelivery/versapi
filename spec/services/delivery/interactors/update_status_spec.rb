require "rails_helper"

RSpec.describe Delivery::Interactors::UpdateStatus do
  let(:shop) { create(:shop, approved: true) }
  let(:delivery_person) { create(:user, shop: shop, role: :delivery_man) }

  describe "#call" do
    context "valid transition: ready → left_for_delivery" do
      let!(:order) do
        create(:order, shop: shop, status: :ready, delivery_person_user_id: delivery_person.id)
      end

      subject(:service) do
        described_class.call(
          delivery_person: delivery_person,
          order_id: order.id,
          status: "left_for_delivery"
        )
      end

      it "updates the order status" do
        expect(service.success?).to be true
        expect(service.order.status).to eq("left_for_delivery")
      end
    end

    context "valid transition: left_for_delivery → delivered" do
      let!(:order) do
        create(:order, shop: shop, status: :left_for_delivery, delivery_person_user_id: delivery_person.id)
      end

      subject(:service) do
        described_class.call(
          delivery_person: delivery_person,
          order_id: order.id,
          status: "delivered"
        )
      end

      it "updates the order status" do
        expect(service.success?).to be true
        expect(service.order.status).to eq("delivered")
      end
    end

    context "invalid transition" do
      let!(:order) do
        create(:order, shop: shop, status: :received, delivery_person_user_id: delivery_person.id)
      end

      subject(:service) do
        described_class.call(
          delivery_person: delivery_person,
          order_id: order.id,
          status: "delivered"
        )
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("não permitida")
      end
    end

    context "when order does not belong to delivery person" do
      let!(:order) { create(:order, shop: shop, status: :ready) }

      subject(:service) do
        described_class.call(
          delivery_person: delivery_person,
          order_id: order.id,
          status: "left_for_delivery"
        )
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Pedido não encontrado")
      end
    end
  end
end
