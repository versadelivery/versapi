require "rails_helper"

RSpec.describe OrderItems::Interactors::FindCatalogItem do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop, active: true) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, active: true) }
  let(:order) { create(:order, shop: shop) }

  # Make catalog_item available today by setting the day_active field
  before do
    day = Time.current.strftime("%A").downcase
    catalog_item.update!("#{day}_active" => true)
  end

  describe "#call" do
    context "when catalog item exists and is valid" do
      let(:item) { { catalog_item_id: catalog_item.id } }

      subject(:service) { described_class.call(order: order, item: item, shop: shop) }

      it "succeeds and returns the catalog item" do
        expect(service.success?).to be true
        expect(service.catalog_item).to eq(catalog_item)
      end
    end

    context "when the item's category is inactive" do
      let(:category) { create(:catalog_category, shop: shop, name: "Carnes bovinas", active: false) }
      let(:catalog_group) { create(:catalog_group, shop: shop, active: true, catalog_category: category) }
      let(:item) { { catalog_item_id: catalog_item.id } }

      it "fails with a readable message" do
        result = described_class.call(order: order, item: item, shop: shop)
        expect(result.success?).to be false
        expect(result.error).to eq("A categoria 'Carnes bovinas' está desativada no momento")
      end
    end

    context "when the item's category is not available today" do
      let(:today) { Time.current.strftime("%A").downcase }
      let(:category) { create(:catalog_category, shop: shop, name: "Carnes bovinas") }
      let(:catalog_group) { create(:catalog_group, shop: shop, active: true, catalog_category: category) }
      let(:item) { { catalog_item_id: catalog_item.id } }

      before do
        CatalogCategory::DAY_KEYS.each { |day| category.assign_attributes("#{day}_active" => day != today) }
        category.save!
      end

      it "fails telling on which days it is available" do
        result = described_class.call(order: order, item: item, shop: shop)
        expect(result.success?).to be false
        expect(result.error).to start_with("A categoria 'Carnes bovinas' não está disponível hoje")
        expect(result.error).to include("Disponível: ")
      end
    end

    context "when the item's category is available today" do
      let(:category) { create(:catalog_category, shop: shop) }
      let(:catalog_group) { create(:catalog_group, shop: shop, active: true, catalog_category: category) }

      it "succeeds" do
        result = described_class.call(order: order, item: { catalog_item_id: catalog_item.id }, shop: shop)
        expect(result.success?).to be true
      end
    end

    context "when catalog_item_id does not exist" do
      let(:item) { { catalog_item_id: 99999 } }

      subject(:service) { described_class.call(order: order, item: item, shop: shop) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when catalog item belongs to a different shop" do
      let(:other_shop) { create(:shop, approved: true) }
      let(:other_group) { create(:catalog_group, shop: other_shop) }
      let(:other_item) { create(:catalog_item, catalog_group: other_group, active: true) }
      let(:item) { { catalog_item_id: other_item.id } }

      before do
        day = Time.current.strftime("%A").downcase
        other_item.update!("#{day}_active" => true)
      end

      subject(:service) { described_class.call(order: order, item: item, shop: shop) }

      it "fails with shop mismatch error" do
        expect(service.success?).to be false
        expect(service.error).to include("não pertence a esta loja")
      end
    end

    context "when catalog item is not active" do
      before { catalog_item.update!(active: false) }

      let(:item) { { catalog_item_id: catalog_item.id } }

      subject(:service) { described_class.call(order: order, item: item, shop: shop) }

      it "fails with item inactive error" do
        expect(service.success?).to be false
        expect(service.error).to include("desativado")
      end
    end

    context "when catalog group is not active" do
      before { catalog_group.update!(active: false) }

      let(:item) { { catalog_item_id: catalog_item.id } }

      subject(:service) { described_class.call(order: order, item: item, shop: shop) }

      it "fails with group inactive error" do
        expect(service.success?).to be false
        expect(service.error).to include("desativada")
      end
    end

    context "when catalog item is not available today" do
      before do
        day = Time.current.strftime("%A").downcase
        catalog_item.update!("#{day}_active" => false)
      end

      let(:item) { { catalog_item_id: catalog_item.id } }

      subject(:service) { described_class.call(order: order, item: item, shop: shop) }

      it "fails with not available today error" do
        expect(service.success?).to be false
        expect(service.error).to include("não está disponível hoje")
      end
    end

    context "when the item is hidden from a sales channel" do
      let(:item) { { catalog_item_id: catalog_item.id } }
      let(:staff) { create(:user, shop: shop) }

      it "rejects a customer order when the item is off the catalog" do
        catalog_item.update!(available_catalog: false)

        result = described_class.call(order: order, item: item, shop: shop)
        expect(result.success?).to be false
        expect(result.error).to eq("O item '#{catalog_item.name}' não está disponível no catálogo")
      end

      it "still accepts a PDV order when the item is off the catalog" do
        catalog_item.update!(available_catalog: false)
        order.update!(created_by_user: staff)

        expect(described_class.call(order: order, item: item, shop: shop).success?).to be true
      end

      it "rejects a PDV order when the item is off the PDV" do
        catalog_item.update!(available_pdv: false)
        order.update!(created_by_user: staff)

        expect(described_class.call(order: order, item: item, shop: shop).error).to include("no PDV")
      end
    end
  end
end
