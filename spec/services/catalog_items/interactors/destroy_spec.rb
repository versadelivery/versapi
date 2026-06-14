require "rails_helper"

RSpec.describe CatalogItems::Interactors::Destroy do
  let(:shop) { create(:shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }

  describe "#call" do
    subject(:service) { described_class.call(catalog_item: catalog_item) }

    it "destroys the catalog item" do
      catalog_item # ensure it's created
      expect { service }.to change(CatalogItem, :count).by(-1)
      expect(service.success?).to be true
    end
  end
end
