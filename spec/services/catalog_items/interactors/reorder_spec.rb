require "rails_helper"

RSpec.describe CatalogItems::Interactors::Reorder do
  let(:shop) { create(:shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let!(:item1) { create(:catalog_item, catalog_group: catalog_group) }
  let!(:item2) { create(:catalog_item, catalog_group: catalog_group) }
  let!(:item3) { create(:catalog_item, catalog_group: catalog_group) }

  describe "#call" do
    subject(:service) do
      described_class.call(
        shop: shop,
        catalog_group_id: catalog_group.id,
        ordered_ids: [ item3.id, item1.id, item2.id ]
      )
    end

    context "with valid IDs" do
      it "reorders the items" do
        expect(service.success?).to be true
        expect(item3.reload.priority).to be < item1.reload.priority
        expect(item1.reload.priority).to be < item2.reload.priority
      end
    end

    context "with a group from another shop" do
      let(:stranger_group) { create(:catalog_group, shop: create(:shop)) }
      let!(:stranger_item) { create(:catalog_item, catalog_group: stranger_group, priority: 7) }

      it "fails and leaves the other shop untouched" do
        result = described_class.call(shop: shop, catalog_group_id: stranger_group.id, ordered_ids: [ stranger_item.id ])

        expect(result.success?).to be false
        expect(stranger_item.reload.priority).to eq(7)
      end
    end

    context "with IDs from another group" do
      let(:other_group) { create(:catalog_group, shop: shop) }
      let!(:other_item) { create(:catalog_item, catalog_group: other_group) }

      subject(:service) do
        described_class.call(
          shop: shop,
          catalog_group_id: catalog_group.id,
          ordered_ids: [ item1.id, other_item.id ]
        )
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("do not belong to this group")
      end
    end
  end
end
