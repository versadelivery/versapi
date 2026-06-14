require "rails_helper"

RSpec.describe Orders::Interactors::ApplyPaymentMethodAdjustment do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, total_items_price: 100.0, total_price: 100.0) }

  def create_payment_config(overrides = {})
    defaults = {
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

  describe "#call" do
    context "when payment_method param is blank" do
      subject(:service) { described_class.call(order: order, params: {}) }

      it "succeeds without updating the order" do
        expect(service.success?).to be true
        expect(order.reload.payment_adjustment_amount).to be_nil.or eq(0)
      end
    end

    context "when shop has no payment config" do
      subject(:service) { described_class.call(order: order, params: { payment_method: "cash" }) }

      it "succeeds without applying any adjustment" do
        expect(service.success?).to be true
      end
    end

    context "when adjustment_type is none" do
      before { create_payment_config(cash_adjustment_type: :none, cash_adjustment_value: 0) }

      subject(:service) { described_class.call(order: order, params: { payment_method: "cash" }) }

      it "does not update payment_adjustment_amount" do
        service
        expect(order.reload.payment_adjustment_amount).to be_nil.or eq(0)
      end
    end

    context "when applying a fixed surcharge" do
      before do
        create_payment_config(
          credit_adjustment_type: :surcharge,
          credit_value_type: :fixed,
          credit_adjustment_value: 5.0
        )
      end

      subject(:service) { described_class.call(order: order, params: { payment_method: "credit" }) }

      it "adds fixed surcharge to order" do
        service
        expect(order.reload.payment_adjustment_amount).to eq(5.0)
      end
    end

    context "when applying a percentage surcharge" do
      before do
        create_payment_config(
          credit_adjustment_type: :surcharge,
          credit_value_type: :percentage,
          credit_adjustment_value: 10.0
        )
      end

      subject(:service) { described_class.call(order: order, params: { payment_method: "credit" }) }

      it "calculates percentage surcharge on total_items_price" do
        service
        expect(order.reload.payment_adjustment_amount).to eq(10.0) # 10% of 100
      end
    end

    context "when applying a fixed discount" do
      before do
        create_payment_config(
          manual_pix_adjustment_type: :discount,
          manual_pix_value_type: :fixed,
          manual_pix_adjustment_value: 8.0
        )
      end

      subject(:service) { described_class.call(order: order, params: { payment_method: "manual_pix" }) }

      it "applies negative fixed discount" do
        service
        expect(order.reload.payment_adjustment_amount).to eq(-8.0)
      end
    end

    context "when applying a percentage discount" do
      before do
        create_payment_config(
          cash_adjustment_type: :discount,
          cash_value_type: :percentage,
          cash_adjustment_value: 5.0
        )
      end

      subject(:service) { described_class.call(order: order, params: { payment_method: "cash" }) }

      it "calculates negative percentage discount" do
        service
        expect(order.reload.payment_adjustment_amount).to eq(-5.0) # -5% of 100
      end
    end
  end
end
