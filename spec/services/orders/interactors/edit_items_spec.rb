require "rails_helper"

RSpec.describe Orders::Interactors::EditItems do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0) }
  let(:order) { create(:order, shop: shop, total_items_price: 20.0, total_price: 20.0) }
  let!(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }

  describe "#call" do
    context "when order is nil" do
      subject(:service) { described_class.call(order: nil, params: { items: [] }) }

      it "fails with order not found message" do
        expect(service.success?).to be false
        expect(service.message).to include("Pedido não encontrado")
      end
    end

    context "when no items params provided" do
      subject(:service) { described_class.call(order: order, params: {}) }

      it "succeeds without modifying items" do
        expect(service.success?).to be true
        expect(order_item.reload.quantity).to eq(1)
      end
    end

    context "when updating item quantity" do
      let(:params) { { items: [ { id: order_item.id, quantity: 3 } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the quantity" do
        service
        expect(order_item.reload.quantity).to eq(3)
      end

      it "recalculates the order total" do
        service
        order.reload
        expect(order.total_items_price).to be_present
      end
    end

    context "when updating item price" do
      let(:params) { { items: [ { id: order_item.id, price: 25.0 } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the price" do
        service
        expect(order_item.reload.price).to eq(25.0)
      end
    end

    context "when updating item observation" do
      let(:params) { { items: [ { id: order_item.id, observation: "Sem cebola" } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the observation" do
        service
        expect(order_item.reload.observation).to eq("Sem cebola")
      end
    end

    context "when item_id does not belong to the order" do
      let(:params) { { items: [ { id: 99999, quantity: 5 } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "skips the item without error" do
        expect(service.success?).to be true
      end
    end

    context "when updating extras" do
      let(:catalog_extra) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Extra Queijo", price: 2.0) }
      let(:params) { { items: [ { id: order_item.id, extras_ids: [ catalog_extra.id ] } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "creates order item extras" do
        service
        expect(order_item.order_item_extras.count).to eq(1)
        expect(order_item.order_item_extras.first.name).to eq("Extra Queijo")
      end
    end

    context "when clearing extras with empty array" do
      let(:catalog_extra) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Extra Queijo", price: 2.0) }

      before do
        order_item.order_item_extras.create!(catalog_item_extra: catalog_extra, name: catalog_extra.name, price: catalog_extra.price)
      end

      let(:params) { { items: [ { id: order_item.id, extras_ids: [] } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "removes all extras" do
        service
        expect(order_item.order_item_extras.count).to eq(0)
      end
    end

    context "when updating prepare_methods" do
      let(:prepare_method) { CatalogItemPrepareMethod.create!(catalog_item: catalog_item, name: "Bem passado") }
      let(:params) { { items: [ { id: order_item.id, prepare_methods_ids: [ prepare_method.id ] } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "creates order item prepare methods" do
        service
        expect(order_item.order_item_prepare_methods.count).to eq(1)
        expect(order_item.order_item_prepare_methods.first.name).to eq("Bem passado")
      end
    end

    context "when clearing prepare_methods with empty array" do
      let(:prepare_method) { CatalogItemPrepareMethod.create!(catalog_item: catalog_item, name: "Ao ponto") }

      before do
        order_item.order_item_prepare_methods.create!(catalog_item_prepare_method: prepare_method, name: prepare_method.name)
      end

      let(:params) { { items: [ { id: order_item.id, prepare_methods_ids: [] } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "removes all prepare methods" do
        service
        expect(order_item.order_item_prepare_methods.count).to eq(0)
      end
    end

    context "when updating steps" do
      let(:catalog_step) { create(:catalog_item_step, catalog_item: catalog_item) }
      let(:step_option) { create(:catalog_item_step_option, catalog_item_step: catalog_step) }

      let(:params) do
        {
          items: [ {
            id: order_item.id,
            steps: [ { catalog_item_step_id: catalog_step.id, catalog_item_step_option_id: step_option.id } ]
          } ]
        }
      end

      subject(:service) { described_class.call(order: order, params: params) }

      it "creates order item steps" do
        service
        expect(order_item.order_item_steps.count).to eq(1)
      end

      it "snapshots the step option price" do
        service
        expect(order_item.order_item_steps.first.price).to eq(step_option.price)
      end
    end

    context "when a required step is missing from the update" do
      let!(:required_step) { create(:catalog_item_step, catalog_item: catalog_item, name: "Escolha o pão", required: true) }
      let(:params) { { items: [ { id: order_item.id, steps: [] } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "fails with a descriptive error" do
        expect(service.success?).to be false
        expect(service.message).to include("Selecione uma opção para a etapa obrigatória 'Escolha o pão'")
      end
    end

    context "when a transaction error occurs" do
      let(:params) { { items: [ { id: order_item.id, quantity: 2 } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      before do
        allow(order).to receive(:order_items).and_raise(StandardError, "DB failure")
      end

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.message).to include("Erro ao editar itens")
      end
    end
  end
end
