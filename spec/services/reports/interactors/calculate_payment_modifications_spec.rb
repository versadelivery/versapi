require "rails_helper"

RSpec.describe Reports::Interactors::CalculatePaymentModifications do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, name: "João") }

  describe "#call" do
    context "when there are payment modifications" do
      let(:order) { create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered, payment_method: :credit) }

      before do
        Audited::Audit.create!(
          auditable: order,
          user: user,
          action: "update",
          audited_changes: { "payment_method" => [ "cash", "credit" ] },
          version: 1,
          created_at: "2026-02-15 10:00:00"
        )
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns modifications with translated labels" do
        expect(service.modifications.length).to eq(1)
        mod = service.modifications.first
        expect(mod[:old_payment_method]).to eq("Dinheiro")
        expect(mod[:new_payment_method]).to eq("Crédito")
        expect(mod[:user_name]).to eq("João")
      end

      it "returns summary" do
        expect(service.summary[:total_modifications]).to eq(1)
        expect(service.summary[:total_orders_affected]).to eq(1)
      end
    end

    context "when there are no payment modifications" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns empty modifications" do
        expect(service.modifications).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_modifications]).to eq(0)
        expect(service.summary[:total_orders_affected]).to eq(0)
      end
    end

    context "when shop is nil" do
      subject(:service) do
        described_class.call(shop: nil, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when start_date is missing" do
      subject(:service) do
        described_class.call(shop: shop, start_date: nil, end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("início")
      end
    end
  end
end
