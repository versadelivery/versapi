require "rails_helper"

RSpec.describe OrderItems::Interactors::CreateSteps do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }
  let(:order) { create(:order, shop: shop) }
  let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item) }
  let(:catalog_step) { create(:catalog_item_step, catalog_item: catalog_item) }
  let(:catalog_step_option) { create(:catalog_item_step_option, catalog_item_step: catalog_step) }

  describe "#call" do
    context "when no steps are provided" do
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1 } }

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "succeeds without creating steps" do
        expect(service.success?).to be true
        expect(service.order_item_steps).to be_nil
      end
    end

    context "when steps are provided" do
      let(:step_data) do
        {
          catalog_item_step_id: catalog_step.id,
          catalog_item_step_option_id: catalog_step_option.id
        }
      end
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1, steps: [ step_data ] } }

      before do
        step_result = double(success?: true)
        allow(OrderItemSteps::Organizers::Create).to receive(:call).and_return(step_result)
      end

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "calls the step creation organizer for each step" do
        expect(OrderItemSteps::Organizers::Create).to receive(:call).with(
          order_item: order_item,
          step: step_data,
          catalog_item: catalog_item
        )
        service
      end

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "returns the created step results" do
        expect(service.order_item_steps).to be_an(Array)
        expect(service.order_item_steps.length).to eq(1)
      end
    end

    context "when a required step is missing from the selection" do
      let!(:required_step) { create(:catalog_item_step, catalog_item: catalog_item, name: "Escolha o pão", required: true) }
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1 } }

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "fails with a descriptive error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Selecione uma opção para a etapa obrigatória 'Escolha o pão'")
      end
    end

    context "when an optional step has no selection" do
      let!(:optional_step) { create(:catalog_item_step, catalog_item: catalog_item, required: false) }
      let(:item) { { catalog_item_id: catalog_item.id, quantity: 1 } }

      subject(:service) { described_class.call(order_item: order_item, item: item, catalog_item: catalog_item) }

      it "succeeds without requiring a selection" do
        expect(service.success?).to be true
      end
    end
  end
end
