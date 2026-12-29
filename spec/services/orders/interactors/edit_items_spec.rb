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

    context "when editing the weight of a weight-based item" do
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 12.0, item_type: :weight_per_kg) }
      let!(:order_item) do
        create(:order_item, order: order, catalog_item: catalog_item, item_type: :weight_per_kg,
                            price: 12.0, quantity: 1, weight: 1.0, total_price: 12.0)
      end
      let(:params) { { items: [ { id: order_item.id, weight: 2.2 } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "updates the weight and recalculates the item and order totals" do
        expect(service.success?).to be true
        expect(order_item.reload.weight).to eq(2.2)
        expect(order_item.total_price).to eq(26.4)
        expect(order.reload.total_items_price).to eq(26.4)
        expect(order.total_price).to eq(26.4)
      end

      it "keeps extras in the recalculated total" do
        extra = CatalogItemExtra.create!(catalog_item: catalog_item, name: "Tempero", price: 2.0)
        order_item.order_item_extras.create!(catalog_item_extra: extra, name: extra.name, price: extra.price)

        service

        expect(order_item.reload.total_price).to eq(28.4)
      end

      it "keeps three decimals of the weight (1.2 kg edited to 1.359 kg is not rounded to 1.3)" do
        order_item.update!(weight: 1.2)

        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 1.359 } ] })

        expect(order_item.reload.weight).to eq(BigDecimal("1.359"))
        expect(order_item.total_price).to eq((12.0 * 1.359).round(2))
      end

      it "treats a weight changed by the staff as the total of all units (label), not per unit" do
        order_item.update!(quantity: 2, weight: 1.203)

        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 2.406 } ] })

        expect(order_item.reload).to have_attributes(weight: BigDecimal("2.406"), weight_total: true, quantity: 2)
        expect(order_item.total_price).to eq((12.0 * 2.406).round(2))
      end

      it "keeps the per-unit weight when the staff does not touch the weight" do
        order_item.update!(quantity: 2, weight: 1.203)

        described_class.call(order: order, params: { items: [ { id: order_item.id, observation: "x" } ] })

        expect(order_item.reload.weight_total).to be false
        expect(order_item.total_price).to eq((12.0 * 1.203 * 2).round(2))
      end

      it "persists weight_confirmed together with the weight" do
        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 1.57, weight_confirmed: true } ] })

        expect(order_item.reload).to have_attributes(weight: 1.57, weight_confirmed: true)
      end

      it "reads weight_confirmed sent as a string" do
        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 1.57, weight_confirmed: "true" } ] })

        expect(order_item.reload.weight_confirmed).to be true
      end

      it "keeps weight_confirmed false when only the weight is sent" do
        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 1.57 } ] })

        expect(order_item.reload.weight_confirmed).to be false
      end

      it "does not clear a confirmed line when a later edit sends only the weight" do
        order_item.update!(weight_confirmed: true)

        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 2.0 } ] })

        expect(order_item.reload).to have_attributes(weight: 2.0, weight_confirmed: true)
      end

      it "treats weight_confirmed false as not confirmed" do
        described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 1.57, weight_confirmed: false } ] })

        expect(order_item.reload.weight_confirmed).to be false
      end

      it "does not confirm anything when the weight is refused" do
        result = described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 0, weight_confirmed: true } ] })

        expect(result.success?).to be false
        expect(order_item.reload.weight_confirmed).to be false
      end

      it "rejects a non-positive weight and leaves the item untouched" do
        result = described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 0 } ] })

        expect(result.success?).to be false
        expect(order_item.reload.weight).to eq(1.0)
        expect(order_item.total_price).to eq(12.0)
      end
    end

    context "when sending a weight for an item not sold by weight" do
      subject(:service) { described_class.call(order: order, params: { items: [ { id: order_item.id, weight: 2 } ] }) }

      it "fails with a readable message" do
        expect(service.success?).to be false
        expect(service.message).to include("não é vendido por peso")
        expect(order_item.reload.weight).to be_nil
      end
    end

    context "when changing extras of a unit item" do
      let(:catalog_extra) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Queijo", price: 3.0) }
      let(:params) { { items: [ { id: order_item.id, extras_ids: [ catalog_extra.id ] } ] } }

      it "recalculates the item total with the new extras" do
        described_class.call(order: order, params: params)

        expect(order_item.reload.total_price).to eq(23.0)
        expect(order.reload.total_price).to eq(23.0)
      end
    end

    context "when updating item price" do
      let(:params) { { items: [ { id: order_item.id, price: 25.0 } ] } }

      subject(:service) { described_class.call(order: order, params: params) }

      it "ignores the price sent by the client" do
        expect { service }.not_to(change { order_item.reload.price })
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

    context "editing extras, prepare methods and steps of an order item (diff based)" do
      let(:other_item) { create(:catalog_item, catalog_group: catalog_group, price: 5.0) }
      let(:queijo) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Queijo", price: 3.0) }
      let(:bacon) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Bacon", price: 4.0) }
      let(:bife) { CatalogItemPrepareMethod.create!(catalog_item: catalog_item, name: "Bife") }
      let(:cubos) { CatalogItemPrepareMethod.create!(catalog_item: catalog_item, name: "Cubos") }

      def edit(item_params)
        described_class.call(order: order, params: { items: [ { id: order_item.id }.merge(item_params) ] })
      end

      describe "extras" do
        it "keeps the price snapshot of an extra that stays selected and adds the new one at the current price" do
          order_item.order_item_extras.create!(catalog_item_extra: queijo, name: "Queijo", price: 3.0)
          queijo.update!(price: 9.0)

          result = edit(extras_ids: [ queijo.id, bacon.id ])

          expect(result.success?).to be true
          prices = order_item.order_item_extras.reload.to_h { |e| [ e.name, e.price.to_f ] }
          expect(prices).to eq("Queijo" => 3.0, "Bacon" => 4.0)
          expect(order_item.reload.total_price).to eq(27.0)
        end

        it "removes only the extras that were deselected" do
          order_item.order_item_extras.create!(catalog_item_extra: queijo, name: "Queijo", price: 3.0)
          order_item.order_item_extras.create!(catalog_item_extra: bacon, name: "Bacon", price: 4.0)

          edit(extras_ids: [ bacon.id ])

          expect(order_item.order_item_extras.reload.map(&:name)).to eq([ "Bacon" ])
        end

        it "keeps an extra whose catalog entry was deleted (cannot be represented by an id)" do
          order_item.order_item_extras.create!(catalog_item_extra: nil, name: "Extra antigo", price: 1.5)

          edit(extras_ids: [ queijo.id ])

          expect(order_item.order_item_extras.reload.map(&:name)).to match_array([ "Extra antigo", "Queijo" ])
        end

        it "fails (instead of silently skipping) when an id belongs to another item, leaving everything untouched" do
          foreign = CatalogItemExtra.create!(catalog_item: other_item, name: "Alheio", price: 1.0)
          order_item.order_item_extras.create!(catalog_item_extra: queijo, name: "Queijo", price: 3.0)

          result = edit(extras_ids: [ foreign.id ])

          expect(result.success?).to be false
          expect(result.message).to include("Adicional não encontrado")
          expect(order_item.order_item_extras.reload.map(&:name)).to eq([ "Queijo" ])
        end

        it "ignores repeated ids" do
          edit(extras_ids: [ queijo.id, queijo.id.to_s ])
          expect(order_item.order_item_extras.reload.size).to eq(1)
        end
      end

      describe "items whose catalog item no longer exists" do
        before { order_item.update_columns(catalog_item_id: nil) }

        it "accepts empty option lists (nothing to do)" do
          result = edit(extras_ids: [], prepare_methods_ids: [], steps: [])
          expect(result.success?).to be true
        end

        it "still refuses to add options" do
          result = edit(extras_ids: [ queijo.id ])
          expect(result.success?).to be false
          expect(result.message).to include("não existe mais no cardápio")
        end
      end

      describe "prepare methods" do
        it "adds and removes only what changed, keeping the snapshot name" do
          order_item.order_item_prepare_methods.create!(catalog_item_prepare_method: bife, name: "Bife (nome antigo)")

          edit(prepare_methods_ids: [ bife.id, cubos.id ])

          expect(order_item.order_item_prepare_methods.reload.map(&:name)).to match_array([ "Bife (nome antigo)", "Cubos" ])

          edit(prepare_methods_ids: [ cubos.id ])
          expect(order_item.order_item_prepare_methods.reload.map(&:name)).to eq([ "Cubos" ])
        end

        it "keeps a prepare method whose catalog entry was deleted" do
          order_item.order_item_prepare_methods.create!(catalog_item_prepare_method: nil, name: "Método antigo")
          edit(prepare_methods_ids: [ bife.id ])
          expect(order_item.order_item_prepare_methods.reload.map(&:name)).to match_array([ "Método antigo", "Bife" ])
        end

        it "fails for an id that is not a prepare method of the item" do
          foreign = CatalogItemPrepareMethod.create!(catalog_item: other_item, name: "Alheio")
          result = edit(prepare_methods_ids: [ foreign.id ])
          expect(result.success?).to be false
          expect(result.message).to include("Modo de preparo não encontrado")
        end

        it "enforces the item's limit with a readable message" do
          catalog_item.update!(prepare_methods_limit: 1)
          result = edit(prepare_methods_ids: [ bife.id, cubos.id ])
          expect(result.success?).to be false
          expect(result.message).to include("no máximo 1 modo(s) de preparo")
          expect(order_item.order_item_prepare_methods.reload).to be_empty
        end
      end

      describe "steps (montagem)" do
        let!(:ponto) { CatalogItemStep.create!(catalog_item: catalog_item, name: "Ponto", required: true) }
        let!(:mal) { CatalogItemStepOption.create!(catalog_item_step: ponto, name: "Mal passado", price: 0) }
        let!(:bem) { CatalogItemStepOption.create!(catalog_item_step: ponto, name: "Bem passado", price: 2.0) }
        let!(:molho) { CatalogItemStep.create!(catalog_item: catalog_item, name: "Molho", required: false) }
        let!(:barbecue) { CatalogItemStepOption.create!(catalog_item_step: molho, name: "Barbecue", price: 1.0) }

        def pick(step, option)
          { catalog_item_step_id: step.id, catalog_item_step_option_id: option.id }
        end

        before do
          order_item.order_item_steps.create!(catalog_item_step: ponto, catalog_item_step_option: mal, name: "Ponto", value: "Mal passado", price: 0)
        end

        it "changes the chosen option of a step and recalculates the item total" do
          result = edit(steps: [ pick(ponto, bem) ])

          expect(result.success?).to be true
          step = order_item.order_item_steps.reload.first
          expect([ step.value, step.price.to_f ]).to eq([ "Bem passado", 2.0 ])
          expect(order_item.reload.total_price).to eq(22.0)
        end

        it "adds an optional step and removes it again" do
          edit(steps: [ pick(ponto, mal), pick(molho, barbecue) ])
          expect(order_item.order_item_steps.reload.map(&:value)).to match_array([ "Mal passado", "Barbecue" ])
          expect(order_item.reload.total_price).to eq(21.0)

          edit(steps: [ pick(ponto, mal) ])
          expect(order_item.order_item_steps.reload.map(&:value)).to eq([ "Mal passado" ])
          expect(order_item.reload.total_price).to eq(20.0)
        end

        it "keeps the snapshot of a step that did not change" do
          mal.update!(price: 7.0, name: "Mal passado (novo nome)")
          edit(steps: [ pick(ponto, mal), pick(molho, barbecue) ])
          kept = order_item.order_item_steps.reload.find { |s| s.catalog_item_step_id == ponto.id }
          expect([ kept.value, kept.price.to_f ]).to eq([ "Mal passado", 0.0 ])
        end

        it "uses the 'highest' assembly pricing mode like order creation" do
          catalog_item.update!(assembly_pricing_mode: "highest")
          edit(steps: [ pick(ponto, bem), pick(molho, barbecue) ])
          expect(order_item.reload.total_price).to eq(24.0)
        end

        it "refuses to drop a required step" do
          result = edit(steps: [ pick(molho, barbecue) ])
          expect(result.success?).to be false
          expect(result.message).to include("etapa obrigatória 'Ponto'")
          expect(order_item.order_item_steps.reload.map(&:value)).to eq([ "Mal passado" ])
        end

        it "refuses an option from another item" do
          foreign_step = CatalogItemStep.create!(catalog_item: other_item, name: "Alheia", required: false)
          foreign_option = CatalogItemStepOption.create!(catalog_item_step: foreign_step, name: "X", price: 0)

          result = edit(steps: [ pick(ponto, mal), { catalog_item_step_id: foreign_step.id, catalog_item_step_option_id: foreign_option.id } ])

          expect(result.success?).to be false
          expect(result.message).to include("Opção de etapa não encontrada")
          expect(order_item.order_item_steps.reload.size).to eq(1)
        end

        it "derives the step from the option (ignores a mismatching step id sent by the client)" do
          edit(steps: [ { catalog_item_step_id: molho.id, catalog_item_step_option_id: bem.id } ])
          expect(order_item.order_item_steps.reload.map(&:catalog_item_step_id)).to eq([ ponto.id ])
        end

        it "refuses two options for the same step" do
          result = edit(steps: [ pick(ponto, mal), pick(ponto, bem) ])
          expect(result.success?).to be false
          expect(result.message).to include("apenas uma opção")
        end

        it "keeps a step whose chosen option was deleted from the catalog (option id nulled by the FK) and counts it as chosen" do
          order_item.order_item_steps.destroy_all
          order_item.order_item_steps.create!(catalog_item_step: ponto, catalog_item_step_option: nil, name: "Ponto", value: "Opção apagada", price: 1.0)

          result = edit(steps: [ pick(molho, barbecue) ])

          expect(result.success?).to be true
          expect(order_item.order_item_steps.reload.map(&:value)).to match_array([ "Opção apagada", "Barbecue" ])
          expect(order_item.reload.total_price).to eq(22.0)
        end

        it "replaces that orphaned choice when the step is picked again" do
          order_item.order_item_steps.destroy_all
          order_item.order_item_steps.create!(catalog_item_step: ponto, catalog_item_step_option: nil, name: "Ponto", value: "Opção apagada", price: 1.0)

          edit(steps: [ pick(ponto, bem) ])

          expect(order_item.order_item_steps.reload.map(&:value)).to eq([ "Bem passado" ])
        end

        it "keeps a step whose catalog entry was deleted" do
          order_item.order_item_steps.create!(catalog_item_step: nil, catalog_item_step_option: nil, name: "Etapa antiga", value: "Opção antiga", price: 1.0)
          edit(steps: [ pick(ponto, mal) ])
          expect(order_item.order_item_steps.reload.map(&:name)).to match_array([ "Ponto", "Etapa antiga" ])
        end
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
