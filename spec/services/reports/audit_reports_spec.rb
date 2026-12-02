require "rails_helper"

RSpec.describe "Relatórios de auditoria: cancelados e preço" do
  let(:shop) { create(:shop) }
  let(:today) { Date.current.iso8601 }

  describe Reports::Interactors::CalculateCancelledOrders do
    it "lista o pedido cancelado com motivo e quem cancelou, e ignora os não cancelados" do
      user = create(:user, shop: shop)
      cancelled = create(:order, shop: shop, status: :received, total_price: 40.0)
      other = create(:order, shop: shop, status: :received, total_price: 10.0)

      Audited.audit_class.as_user(user) do
        cancelled.update!(status: :cancelled, cancellation_reason_type: :out_of_stock, cancellation_reason: "acabou")
      end

      result = described_class.call(shop: shop, start_date: today, end_date: today)

      expect(result.cancellations.map { |c| c[:order_id] }).to eq([ cancelled.id ])
      expect(result.cancellations.first).to include(reason_type: "Sem estoque", reason: "acabou", user_name: user.name, paid: false)
      expect(result.summary).to include(total_cancelled: 1, total_value: 40.0, paid_cancelled: 0)
      expect(other.reload.cancelled_at).to be_nil
    end
  end

  describe Reports::Interactors::CalculatePriceModifications do
    it "registra alteração de preço do item e não registra outras mudanças" do
      user = create(:user, shop: shop)
      group = create(:catalog_group, shop: shop)
      item = create(:catalog_item, catalog_group: group, price: 10.0)

      Audited.audit_class.as_user(user) do
        item.update!(price: 12.5)
        item.update!(description: "novo texto")
      end

      result = described_class.call(shop: shop, start_date: today, end_date: today)

      expect(result.modifications.size).to eq(1)
      expect(result.modifications.first).to include(item_name: item.name, field: "Preço", old_price: 10.0, new_price: 12.5, user_name: user.name)
      expect(result.summary).to include(total_modifications: 1, total_items_affected: 1)
    end
  end
end
