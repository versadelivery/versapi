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

    it "preserves order history while clearing catalog references" do
      order_item = create(:order_item, order: create(:order, shop: shop), catalog_item: catalog_item)
      extra = catalog_item.catalog_item_extras.create!(name: "Molho", price: 2)
      prepare_method = catalog_item.catalog_item_prepare_methods.create!(name: "Frito")
      step = catalog_item.catalog_item_steps.create!(name: "Escolha", required: true)
      option = step.catalog_item_step_options.create!(name: "Opção", price: 3)
      order_extra = OrderItemExtra.create!(order_item: order_item, catalog_item_extra: extra, name: extra.name, price: extra.price)
      order_method = OrderItemPrepareMethod.create!(order_item: order_item, catalog_item_prepare_method: prepare_method, name: prepare_method.name)
      order_step = OrderItemStep.create!(order_item: order_item, catalog_item_step: step, catalog_item_step_option: option, name: step.name, value: option.name, price: option.price)

      expect { service }.to change(CatalogItem, :count).by(-1)

      expect(order_item.reload.catalog_item_id).to be_nil
      expect(order_extra.reload.catalog_item_extra_id).to be_nil
      expect(order_method.reload.catalog_item_prepare_method_id).to be_nil
      expect(order_step.reload.catalog_item_step_id).to be_nil
      expect(order_step.catalog_item_step_option_id).to be_nil
    end
  end
end
