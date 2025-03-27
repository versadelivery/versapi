require "rails_helper"

RSpec.describe CatalogGroups::Interactors::Destroy do
  let(:shop) { create(:shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }

  describe "#call" do
    subject(:service) { described_class.call(shop: shop, group: catalog_group) }

    context "when group belongs to shop" do
      it "deletes the catalog group" do
        expect(service.success?).to be true
      end
    end

    context "when group does not belong to shop" do
      let(:other_shop) { create(:shop) }
      let(:catalog_group) { create(:catalog_group, shop: other_shop) }

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end

    context "when group is not present" do
      subject(:service) { described_class.call(shop: shop, group: nil) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
