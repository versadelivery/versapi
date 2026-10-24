require "rails_helper"

RSpec.describe Orders::Interactors::Create do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer, blocked: false) }

  describe "#call" do
    subject(:service) do
      described_class.call(
        shop: shop,
        customer: customer,
        params: params,
        created_by_user_id: nil
      )
    end

    let(:params) { { payment_method: "cash", withdrawal: false } }

    context "with valid data" do
      it "creates an order" do
        expect { service }.to change(Order, :count).by(1)
        expect(service.success?).to be true
        expect(service.order.shop).to eq(shop)
      end

      it "sets status to received when auto_accept_orders is false" do
        allow(shop).to receive(:auto_accept_orders?).and_return(false)
        expect(service.order.status).to eq("received")
      end

      it "sets status to accepted when auto_accept_orders is true" do
        allow(shop).to receive(:auto_accept_orders?).and_return(true)
        expect(service.order.status).to eq("accepted")
      end
    end

    context "with an order-level observation" do
      let(:params) { { payment_method: "cash", withdrawal: false, observation: "Sem cebola em tudo" } }

      it "stores it on the order" do
        expect(service.order.reload.observation).to eq("Sem cebola em tudo")
      end
    end

    context "when customer is blocked" do
      let(:customer) { create(:customer, blocked: true) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Cliente bloqueado")
      end
    end

    context "without a customer (PDV order)" do
      subject(:service) do
        described_class.call(
          shop: shop,
          customer: nil,
          params: params,
          created_by_user_id: nil
        )
      end

      it "creates the order without a customer" do
        expect { service }.to change(Order, :count).by(1)
        expect(service.order.customer).to be_nil
      end
    end
  end
end
