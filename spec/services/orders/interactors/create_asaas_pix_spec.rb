require "rails_helper"

RSpec.describe Orders::Interactors::CreateAsaasPix do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, total_price: 100.0, payment_method: :asaas_pix) }

  def create_payment_config(overrides = {})
    defaults = {
      asaas_api_key: "api-key-123",
      asaas_document: "11.222.333/0001-81",
      cash_adjustment_value: 0,
      debit_adjustment_value: 0,
      credit_adjustment_value: 0,
      manual_pix_adjustment_value: 0,
      asaas_pix_adjustment_value: 0,
      service_fee_percentage: 0,
      asaas_pix_expiration_minutes: 30
    }
    shop.create_shop_payment_config!(defaults.merge(overrides))
  end

  let(:mock_client) { instance_double(Billing::AsaasClient) }

  describe "#call" do
    context "when order is not asaas_pix payment method" do
      let(:order) { create(:order, shop: shop, payment_method: :cash) }

      subject(:service) { described_class.call(order: order) }

      it "returns early without making API calls" do
        expect(Billing::AsaasClient).not_to receive(:new)
        expect(service.success?).to be true
      end
    end

    context "when payment config has no api key" do
      before do
        config = create_payment_config
        allow(config).to receive(:asaas_api_key).and_return(nil)
        allow(shop).to receive(:shop_payment_config).and_return(config)
      end

      subject(:service) { described_class.call(order: order) }

      it "returns early" do
        expect(service.success?).to be true
      end
    end

    context "when shop has no asaas_document" do
      before do
        config = create_payment_config(asaas_document: nil)
        allow(config).to receive(:asaas_document).and_return(nil)
        allow(shop).to receive(:shop_payment_config).and_return(config)
      end

      subject(:service) { described_class.call(order: order) }

      it "returns early without creating payment" do
        expect(Billing::AsaasClient).not_to receive(:new)
        expect(service.success?).to be true
      end
    end

    context "when all configs are valid" do
      before do
        create_payment_config
        allow(Billing::AsaasClient).to receive(:new).and_return(mock_client)
      end

      context "when customer already exists in asaas" do
        before do
          shop.shop_payment_config.update_column(:asaas_pix_customer_id, "cus_existing")
          allow(mock_client).to receive(:find_customer).with("cus_existing").and_return({
            success: true,
            data: { id: "cus_existing" }
          })
          allow(mock_client).to receive(:create_payment).and_return({
            success: true,
            data: { id: "pay_abc", billingType: "PIX", status: "PENDING" }
          })
          allow(mock_client).to receive(:get_pix_qr_code).and_return({
            success: true,
            data: { payload: "00020101021226860014BR.GOV.BCB.PIX", expirationDate: "2026-01-01" }
          })
        end

        subject(:service) { described_class.call(order: order) }

        it "uses the existing customer id" do
          service
          expect(mock_client).to have_received(:find_customer).with("cus_existing")
        end

        it "updates the order with pix code" do
          service
          order.reload
          expect(order.asaas_payment_id).to eq("pay_abc")
          expect(order.asaas_pix_code).to include("00020101")
        end
      end

      context "when customer does not exist yet" do
        before do
          allow(mock_client).to receive(:create_customer).and_return({
            success: true,
            data: { id: "cus_new" }
          })
          allow(mock_client).to receive(:create_payment).and_return({
            success: true,
            data: { id: "pay_new", billingType: "PIX", status: "PENDING" }
          })
          allow(mock_client).to receive(:get_pix_qr_code).and_return({
            success: true,
            data: { payload: "pix_payload_code", expirationDate: nil }
          })
        end

        subject(:service) { described_class.call(order: order) }

        it "creates a new customer and stores the id" do
          service
          expect(shop.shop_payment_config.reload.asaas_pix_customer_id).to eq("cus_new")
        end

        it "updates the order with pix data" do
          service
          order.reload
          expect(order.asaas_pix_code).to eq("pix_payload_code")
          expect(order.asaas_pix_expires_at).to be_nil
        end
      end

      context "when customer creation fails" do
        before do
          allow(mock_client).to receive(:create_customer).and_return({
            success: false,
            error: "Invalid CPF/CNPJ"
          })
        end

        subject(:service) { described_class.call(order: order) }

        it "returns early without creating payment" do
          expect(mock_client).not_to receive(:create_payment)
          expect(service.success?).to be true
        end
      end

      context "when payment creation fails" do
        before do
          allow(mock_client).to receive(:create_customer).and_return({
            success: true,
            data: { id: "cus_abc" }
          })
          allow(mock_client).to receive(:create_payment).and_return({
            success: false,
            error: "Payment failed"
          })
        end

        subject(:service) { described_class.call(order: order) }

        it "returns early without updating order" do
          service
          order.reload
          expect(order.asaas_pix_code).to be_nil
        end
      end

      context "when QR code fetch fails" do
        before do
          allow(mock_client).to receive(:create_customer).and_return({
            success: true,
            data: { id: "cus_abc" }
          })
          allow(mock_client).to receive(:create_payment).and_return({
            success: true,
            data: { id: "pay_xyz", billingType: "PIX", status: "PENDING" }
          })
          allow(mock_client).to receive(:get_pix_qr_code).and_return({
            success: false,
            error: "QR Code not ready"
          })
        end

        subject(:service) { described_class.call(order: order) }

        it "still saves the payment_id even without QR code" do
          service
          order.reload
          expect(order.asaas_payment_id).to eq("pay_xyz")
          expect(order.asaas_pix_code).to be_nil
        end
      end
    end
  end
end
