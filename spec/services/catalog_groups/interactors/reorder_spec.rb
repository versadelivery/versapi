require "rails_helper"

RSpec.describe CatalogGroups::Interactors::Reorder do
  let(:shop) { create(:shop) }
  let!(:group1) { create(:catalog_group, shop: shop) }
  let!(:group2) { create(:catalog_group, shop: shop) }
  let!(:group3) { create(:catalog_group, shop: shop) }

  describe "#call" do
    subject(:service) do
      described_class.call(
        shop: shop,
        ordered_ids: [ group3.id, group1.id, group2.id ]
      )
    end

    context "with valid IDs" do
      it "reorders the groups" do
        expect(service.success?).to be true
        expect(group3.reload.priority).to be < group1.reload.priority
        expect(group1.reload.priority).to be < group2.reload.priority
      end
    end

    context "with IDs from another shop" do
      let(:other_shop) { create(:shop) }
      let!(:other_group) { create(:catalog_group, shop: other_shop) }

      subject(:service) do
        described_class.call(
          shop: shop,
          ordered_ids: [ group1.id, other_group.id ]
        )
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("do not belong to this shop")
      end
    end
  end
end
