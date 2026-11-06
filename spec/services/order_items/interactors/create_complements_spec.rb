require "rails_helper"

RSpec.describe OrderItems::Interactors::CreateComplements do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }
  let(:order) { create(:order, shop: shop) }
  let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item) }

  describe "#call" do
    context "when no selected_shared_complements_ids are provided" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1 } }

      subject(:service) { described_class.call(order_item: order_item, item: item) }

      it "succeeds without creating complements" do
        expect(service.success?).to be true
        expect(order_item.order_item_complements.count).to eq(0)
      end
    end

    context "when selected_shared_complements_ids are provided" do
      let(:catalog_complement_group) do
        CatalogComplementGroup.create!(shop: shop, name: "Bebidas")
      end
      let(:catalog_complement_option) do
        CatalogComplementOption.create!(catalog_complement_group: catalog_complement_group, name: "Coca-Cola", price: 5.0)
      end
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, selected_shared_complements_ids: [ catalog_complement_option.id ] } }

      subject(:service) { described_class.call(order_item: order_item, item: item) }

      it "creates order item complements" do
        expect { service }.to change { order_item.order_item_complements.count }.by(1)
        expect(service.success?).to be true
      end

      it "associates the correct complement option" do
        service
        complement = order_item.order_item_complements.first
        expect(complement.catalog_complement_option_id).to eq(catalog_complement_option.id)
      end
    end

    context "when complement creation fails" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, selected_shared_complements_ids: [ 99999 ] } }

      subject(:service) { described_class.call(order_item: order_item, item: item) }

      it "refuses an option from another shop" do
        foreign_group = CatalogComplementGroup.create!(shop: create(:shop, approved: true), name: "Alheio")
        foreign = CatalogComplementOption.create!(catalog_complement_group: foreign_group, name: "Extra", price: 1.0)

        result = described_class.call(order_item: order_item, item: { selected_shared_complements_ids: [ foreign.id ] })

        expect(result.success?).to be false
        expect(order_item.order_item_complements.count).to eq(0)
      end

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to include("Complemento inválido")
      end
    end
  end
end
