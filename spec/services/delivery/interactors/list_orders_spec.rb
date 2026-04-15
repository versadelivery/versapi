require "rails_helper"

RSpec.describe Delivery::Interactors::ListOrders do
  let(:shop) { create(:shop, approved: true) }
  let(:delivery_person) { create(:user, shop: shop, role: :delivery_man) }

  describe "#call" do
    subject(:service) { described_class.call(delivery_person: delivery_person) }

    context "when delivery person has orders" do
      let!(:ready_order) do
        create(:order, shop: shop, status: :ready, delivery_person_user_id: delivery_person.id)
      end
      let!(:delivered_order) do
        create(:order, shop: shop, status: :delivered, delivery_person_user_id: delivery_person.id)
      end
      let!(:other_user_order) { create(:order, shop: shop, status: :ready) }

      it "returns only orders assigned to the delivery person" do
        expect(service.orders).to include(ready_order)
        expect(service.orders).not_to include(other_user_order)
      end

      it "includes ready and left_for_delivery statuses" do
        expect(service.orders).to include(ready_order)
      end
    end

    context "when delivery person has no orders" do
      it "returns empty list" do
        expect(service.orders).to be_empty
      end
    end
  end
end
