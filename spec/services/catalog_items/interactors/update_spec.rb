require "rails_helper"

RSpec.describe CatalogItems::Interactors::Update do
  let(:shop) { create(:shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, name: "Old Name", price: 10.0) }

  describe "#call" do
    subject(:service) do
      described_class.call(
        catalog_item: catalog_item,
        params: params
      )
    end

    context "with valid params" do
      let(:params) { { name: "New Name", price: 20.0 } }

      it "updates the catalog item" do
        expect(service.success?).to be true
        expect(service.catalog_item.name).to eq("New Name")
        expect(service.catalog_item.price).to eq(20.0)
      end
    end
  end
end
