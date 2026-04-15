require "rails_helper"

RSpec.describe OrderItems::Interactors::CreateExtras do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }
  let(:order) { create(:order, shop: shop) }
  let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item) }
  let(:catalog_extra) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Queijo Extra", price: 3.0) }

  describe "#call" do
    context "when no extras_ids are provided" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1 } }

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "succeeds without creating extras" do
        expect(service.success?).to be true
        expect(service.order_item_extras).to be_nil
      end
    end

    context "when extras_ids are provided and valid" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, extras_ids: [ catalog_extra.id ] } }

      before do
        extra_result = double(success?: true, order_item_extra: double)
        allow(OrderItemExtras::Organizers::Create).to receive(:call).and_return(extra_result)
      end

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "calls the extra creation organizer" do
        expect(OrderItemExtras::Organizers::Create).to receive(:call).with(
          order_item: order_item,
          extra_id: catalog_extra.id,
          catalog_item_id: catalog_item.id
        )
        service
      end

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when extra creation fails" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, extras_ids: [ catalog_extra.id ] } }

      before do
        failed_result = double(success?: false, error: "Extra not found")
        allow(OrderItemExtras::Organizers::Create).to receive(:call).and_return(failed_result)
      end

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
