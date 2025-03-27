require "rails_helper"

RSpec.describe CatalogGroups::Interactors::List do
  let(:shop) { create(:shop) }
  let!(:catalog_group1) { create(:catalog_group, shop: shop, priority: 2) }
  let!(:catalog_group2) { create(:catalog_group, shop: shop, priority: 1) }
  let!(:catalog_group3) { create(:catalog_group, shop: shop, priority: 3) }

  describe "#call" do
    subject(:service) { described_class.call(shop: shop) }

    context "when shop has catalog groups" do
      it "returns catalog groups ordered by priority" do
        expect(service.success?).to be true
        expect(service.catalog_groups).to eq([ catalog_group2, catalog_group1, catalog_group3 ])
      end
    end

    context "when shop has no catalog groups" do
      let(:empty_shop) { create(:shop) }
      subject(:service) { described_class.call(shop: empty_shop) }

      it "returns empty array" do
        expect(service.success?).to be true
        expect(service.catalog_groups).to be_empty
      end
    end

    context "when shop is not present" do
      subject(:service) { described_class.call(shop: nil) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
