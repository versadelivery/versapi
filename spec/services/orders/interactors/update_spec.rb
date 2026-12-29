require "rails_helper"

RSpec.describe Orders::Interactors::Update do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }
  let(:order) { create(:order, shop: shop, customer: customer) }

  describe "#call" do
    context "when updating status" do
      subject(:service) { described_class.call(order: order, params: { status: "accepted" }) }

      it "updates the order status" do
        expect(service.success?).to be true
        expect(service.order.status).to eq("accepted")
      end
    end

    context "when updating payment_method" do
      subject(:service) { Orders::Organizers::Update.call(order_id: order.id, params: { payment_method: "credit" }) }

      it "updates the payment method" do
        expect(service.success?).to be true
        expect(service.order.payment_method).to eq("credit")
      end
    end

    context "when marking as paid" do
      subject(:service) { described_class.call(order: order, params: { paid_at: true }) }

      it "sets the paid_at timestamp" do
        expect(service.success?).to be true
        expect(service.order.paid_at).to be_present
      end
    end

    context "when updating customer info" do
      let(:params) { { customer: { name: "New Customer Name", phone: "11999990000" } } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the customer" do
        expect(service.success?).to be true
        expect(order.customer.reload.name).to eq("New Customer Name")
      end
    end

    context "when updating address" do
      let(:params) { { address: { address: "Rua Nova", neighborhood: "Centro" } } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "creates order address when not present" do
        expect(service.success?).to be true
        expect(order.reload.order_address).to be_present
        expect(order.order_address.address).to eq("Rua Nova")
      end
    end

    context "when updating existing address" do
      before { order.create_order_address(address: "Old Address", neighborhood: "Old Neighborhood") }

      let(:params) { { address: { address: "New Address" } } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the existing address" do
        expect(service.success?).to be true
        expect(order.order_address.reload.address).to eq("New Address")
      end
    end

    context "when updating with manual_adjustment" do
      let(:order) { create(:order, shop: shop, total_items_price: 100.0, total_price: 100.0) }
      let(:params) { { manual_adjustment: 10.0 } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "ignores the removed manual adjustment field" do
        expect(service.success?).to be true
        expect(service.order.manual_adjustment).to eq(0)
        expect(service.order.total_price).to eq(100.0)
      end
    end

    context "when setting total directly" do
      let(:params) { { total: 200.0 } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "ignores the total sent by the client" do
        expect { service }.not_to(change { order.reload.total_price })
        expect(service.success?).to be true
      end
    end

    context "when updating cancellation_reason" do
      let(:params) { { cancellation_reason: "Customer request" } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "sets the cancellation reason" do
        expect(service.success?).to be true
        expect(service.order.cancellation_reason).to eq("Customer request")
      end
    end

    context "when updating cancellation_reason_type" do
      let(:params) { { cancellation_reason_type: "client_requested" } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "sets the cancellation_reason_type" do
        expect(service.success?).to be true
        expect(service.order.cancellation_reason_type).to eq("client_requested")
      end
    end

    context "when updating delivery_person by name" do
      let(:delivery_user) { create(:user, shop: shop, role: :delivery_man) }

      let(:params) { { delivery_person: delivery_user.name } }

      subject(:service) { described_class.call(order: order, params: params) }

      before { delivery_user }

      it "sets delivery_person and resolves delivery_person_user_id" do
        expect(service.success?).to be true
        expect(service.order.delivery_person).to eq(delivery_user.name)
        expect(service.order.delivery_person_user_id).to eq(delivery_user.id)
      end
    end

    context "when updating delivery_person_user_id directly" do
      let(:delivery_user) { create(:user, shop: shop, role: :delivery_man) }
      let(:params) { { delivery_person_user_id: delivery_user.id } }

      subject(:service) { described_class.call(order: order, params: params) }

      before { delivery_user }

      it "sets delivery_person_user_id" do
        expect(service.success?).to be true
        expect(service.order.delivery_person_user_id).to eq(delivery_user.id)
      end
    end

    context "when updating withdrawal flag" do
      let(:params) { { withdrawal: true } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "sets withdrawal to true" do
        expect(service.success?).to be true
        expect(service.order.withdrawal).to be true
      end
    end

    context "when updating shop info" do
      let(:params) { { shop: { name: "New Shop Name", phone: "11999998888" } } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the shop attributes" do
        expect(service.success?).to be true
        expect(shop.reload.name).to eq("New Shop Name")
        expect(shop.reload.cellphone).to eq("11999998888")
      end
    end

    context "when address complement and reference are updated" do
      let(:params) { { address: { address: "Rua X", complement: "Apto 5", reference: "Prox. padaria" } } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "creates address with complement and reference" do
        expect(service.success?).to be true
        addr = order.reload.order_address
        expect(addr.complement).to eq("Apto 5")
        expect(addr.reference).to eq("Prox. padaria")
      end
    end

    context "when paid_at is false" do
      subject(:service) { described_class.call(order: order, params: { paid_at: false }) }

      it "succeeds but does not set paid_at" do
        expect(service.success?).to be true
        expect(service.order.paid_at).to be_nil
      end
    end

    context "when order update fails due to invalid data" do
      subject(:service) do
        # Force a validation error by passing bad data
        allow(order).to receive(:update).and_return(false)
        allow(order).to receive(:errors).and_return(double(full_messages: [ "is invalid" ]))
        described_class.call(order: order, params: { status: "accepted" })
      end

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end
  end
end
