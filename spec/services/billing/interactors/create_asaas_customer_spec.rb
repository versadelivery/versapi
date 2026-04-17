require "rails_helper"

RSpec.describe Billing::Interactors::CreateAsaasCustomer do
  let(:shop) { create(:shop, cellphone: "(11) 99999-9999") }

  describe "#call" do
    subject(:service) { described_class.call(shop: shop) }

    context "when shop has no billing config" do
      it "fails with an error" do
        expect(service.failure?).to be true
        expect(service.error).to include("configuração de cobrança")
      end
    end

    context "when shop has a billing config with an existing asaas_customer_id" do
      before do
        ShopBillingConfig.create!(
          shop: shop,
          document: "12.345.678/0001-95",
          billing_email: "billing@shop.com",
          asaas_customer_id: "cus_existing123"
        )
      end

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "returns the existing asaas_customer_id without calling Asaas" do
        expect_any_instance_of(Billing::AsaasClient).not_to receive(:create_customer)
        expect(service.asaas_customer_id).to eq("cus_existing123")
      end
    end

    context "when shop has billing config without asaas_customer_id" do
      before do
        ShopBillingConfig.create!(
          shop: shop,
          document: "12.345.678/0001-95",
          billing_email: "billing@shop.com"
        )
      end

      context "when Asaas returns success" do
        before do
          allow_any_instance_of(Billing::AsaasClient).to receive(:create_customer).and_return(
            { success: true, data: { id: "cus_new456" } }
          )
        end

        it "succeeds" do
          expect(service.success?).to be true
        end

        it "sets the asaas_customer_id on context" do
          expect(service.asaas_customer_id).to eq("cus_new456")
        end

        it "persists the asaas_customer_id on the billing config" do
          service
          expect(shop.shop_billing_config.reload.asaas_customer_id).to eq("cus_new456")
        end
      end

      context "when Asaas returns failure" do
        before do
          allow_any_instance_of(Billing::AsaasClient).to receive(:create_customer).and_return(
            { success: false, error: "CPF/CNPJ inválido" }
          )
        end

        it "fails" do
          expect(service.failure?).to be true
        end

        it "sets the error message" do
          expect(service.error).to include("CPF/CNPJ inválido")
        end
      end
    end
  end
end
