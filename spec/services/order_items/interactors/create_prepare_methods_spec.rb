require "rails_helper"

RSpec.describe OrderItems::Interactors::CreatePrepareMethods do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }
  let(:order) { create(:order, shop: shop) }
  let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item) }
  let(:catalog_prepare_method) { create(:catalog_item_prepare_method, catalog_item: catalog_item) }

  describe "#call" do
    context "when no prepare_methods_ids are provided" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1 } }

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "succeeds without creating prepare methods" do
        expect(service.success?).to be true
        expect(service.order_item_prepare_methods).to be_nil
      end
    end

    context "when prepare_methods_ids are provided and valid" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, prepare_methods_ids: [ catalog_prepare_method.id ] } }

      before do
        method_result = double(success?: true, order_item_prepare_method: double)
        allow(OrderItemPrepareMethods::Organizers::Create).to receive(:call).and_return(method_result)
      end

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "calls the prepare method creation organizer" do
        expect(OrderItemPrepareMethods::Organizers::Create).to receive(:call).with(
          order_item: order_item,
          prepare_method_id: catalog_prepare_method.id,
          catalog_item_id: catalog_item.id
        )
        service
      end

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when the item has a fixed selection limit" do
      let(:second_prepare_method) { create(:catalog_item_prepare_method, catalog_item: catalog_item) }
      let(:item) do
        {
          catalog_item_id: catalog_item.id,
          quantity: 1,
          prepare_methods_ids: [ catalog_prepare_method.id, second_prepare_method.id ]
        }
      end

      before { catalog_item.update!(prepare_methods_limit: 1) }

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "rejects selections above the configured limit" do
        expect(service).to be_failure
        expect(service.error).to include("no máximo 1")
      end
    end

    context "when prepare method creation fails" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, prepare_methods_ids: [ catalog_prepare_method.id ] } }

      before do
        failed_result = double(success?: false, error: "Method not found")
        allow(OrderItemPrepareMethods::Organizers::Create).to receive(:call).and_return(failed_result)
      end

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
