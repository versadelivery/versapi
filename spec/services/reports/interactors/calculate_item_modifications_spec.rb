require "rails_helper"

RSpec.describe Reports::Interactors::CalculateItemModifications do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, name: "João") }

  describe "#call" do
    context "when there are item modifications" do
      let(:group) { create(:catalog_group, shop: shop) }
      let(:catalog_item) { create(:catalog_item, catalog_group: group, name: "Coca-Cola") }
      let(:order) { create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered) }
      let!(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, name: "Coca-Cola", quantity: 3, price: 10.0, total_price: 30.0) }

      before do
        Audited::Audit.create!(
          auditable: order_item,
          associated: order,
          user: user,
          action: "update",
          audited_changes: { "quantity" => [ 3, 2 ] },
          version: 1,
          created_at: "2026-02-15 10:00:00"
        )

        Audited::Audit.create!(
          auditable: order_item,
          associated: order,
          user: user,
          action: "destroy",
          audited_changes: {},
          version: 2,
          created_at: "2026-02-16 10:00:00"
        )
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns modifications" do
        expect(service.modifications.length).to eq(2)
      end

      it "describes update changes" do
        update_mod = service.modifications.find { |m| m[:action] == "update" }
        expect(update_mod[:changes]).to include("Quantidade")
        expect(update_mod[:user_name]).to eq("João")
      end

      it "describes destroy changes" do
        destroy_mod = service.modifications.find { |m| m[:action] == "destroy" }
        expect(destroy_mod[:changes]).to eq("Item removido")
      end

      it "returns summary" do
        expect(service.summary[:total_modifications]).to eq(2)
        expect(service.summary[:total_updates]).to eq(1)
        expect(service.summary[:total_removals]).to eq(1)
        expect(service.summary[:total_orders_affected]).to eq(1)
      end
    end

    context "when there are no modifications" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns empty modifications" do
        expect(service.modifications).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_modifications]).to eq(0)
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
