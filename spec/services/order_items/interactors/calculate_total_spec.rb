require "rails_helper"

RSpec.describe OrderItems::Interactors::CalculateTotal do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:order) { create(:order, shop: shop) }

  describe "#call" do
    context "with unit item (no discount)" do
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0, price_with_discount: nil) }
      let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, price_with_discount: nil, quantity: 2, total_price: 0) }

      subject(:service) { described_class.call(order_item: order_item) }

      it "calculates total as price * quantity" do
        service
        expect(order_item.reload.total_price).to eq(40.0)
      end
    end

    context "with unit item with discount" do
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0, price_with_discount: 15.0) }
      let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, price_with_discount: 15.0, quantity: 3, total_price: 0) }

      subject(:service) { described_class.call(order_item: order_item) }

      it "calculates total using discounted price" do
        service
        expect(order_item.reload.total_price).to eq(45.0)
      end
    end

    context "with unit item that has extras" do
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0, price_with_discount: nil) }
      let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, price_with_discount: nil, quantity: 1, total_price: 0) }
      let(:catalog_extra) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Extra", price: 5.0) }

      before do
        order_item.order_item_extras.create!(catalog_item_extra: catalog_extra, name: catalog_extra.name, price: 5.0)
      end

      subject(:service) { described_class.call(order_item: order_item) }

      it "includes extras in the total" do
        service
        expect(order_item.reload.total_price).to eq(25.0)
      end
    end

    context "with shared complements" do
      it "adds the complement price for each unit" do
        catalog_item = create(:catalog_item, catalog_group: catalog_group, price: 20, price_with_discount: nil)
        order_item = create(:order_item, order: order, catalog_item: catalog_item, price: 20, price_with_discount: nil, quantity: 2)
        group = shop.catalog_complement_groups.create!(name: "Extras")
        option = group.catalog_complement_options.create!(name: "Cheese", price: 3)
        order_item.order_item_complements.create!(catalog_complement_option: option)
        described_class.call(order_item: order_item)
        expect(order_item.reload.total_price).to eq(46)
      end
    end

    context "with unit item that has priced steps" do
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0, price_with_discount: nil) }
      let(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, price_with_discount: nil, quantity: 1, total_price: 0) }
      let(:catalog_step) { create(:catalog_item_step, catalog_item: catalog_item) }
      let(:catalog_step_option) { create(:catalog_item_step_option, catalog_item_step: catalog_step, price: 4.0) }

      before do
        order_item.order_item_steps.create!(
          catalog_item_step: catalog_step,
          catalog_item_step_option: catalog_step_option,
          name: catalog_step.name,
          value: catalog_step_option.name,
          price: catalog_step_option.price
        )
      end

      subject(:service) { described_class.call(order_item: order_item) }

      it "includes the step option price in the total" do
        service
        expect(order_item.reload.total_price).to eq(24.0)
      end

      it "can charge the highest selected option for each selected step" do
        catalog_item.update!(assembly_pricing_mode: "highest")
        second_step = create(:catalog_item_step, catalog_item: catalog_item)
        second_option = create(:catalog_item_step_option, catalog_item_step: second_step, price: 2.0)
        order_item.order_item_steps.create!(catalog_item_step: second_step, catalog_item_step_option: second_option,
          name: second_step.name, value: second_option.name, price: second_option.price)

        service

        expect(order_item.reload.total_price).to eq(28.0)
      end
    end

    context "with weight_per_kg item" do
      let(:catalog_item) do
        create(:catalog_item, catalog_group: catalog_group, item_type: :weight_per_kg, price: 50.0,
               price_with_discount: nil, measure_interval: 0.1, min_weight: 0.1, max_weight: 10.0)
      end
      let(:order_item) do
        create(:order_item, order: order, catalog_item: catalog_item, price: 50.0,
               price_with_discount: nil, item_type: :weight_per_kg, weight: 0.5, quantity: nil, total_price: 0)
      end

      subject(:service) { described_class.call(order_item: order_item) }

      it "calculates total as price * weight" do
        service
        expect(order_item.reload.total_price).to eq(25.0)
      end

      it "multiplies the weight total by the quantity" do
        order_item.update!(quantity: 2)
        service
        expect(order_item.reload.total_price).to eq(50.0)
      end

      it "does not multiply by the quantity when the weight is the label total (weight_total)" do
        order_item.update!(quantity: 2, weight: 2.406, weight_total: true, price: 11.9)
        service
        expect(order_item.reload.total_price).to eq((11.9 * 2.406).round(2))
      end

      it "still multiplies extras by the quantity when the weight is the label total" do
        order_item.update!(quantity: 2, weight: 1.0, weight_total: true, price: 10.0)
        extra = CatalogItemExtra.create!(catalog_item: catalog_item, name: "Tempero", price: 2.0)
        order_item.order_item_extras.create!(catalog_item_extra: extra, name: extra.name, price: extra.price)
        service
        expect(order_item.reload.total_price).to eq(14.0)
      end

      it "exposes the total weight of the line" do
        order_item.update!(quantity: 2, weight: 1.203)
        expect(order_item.total_weight).to eq(BigDecimal("2.406"))
        order_item.update!(weight: 2.406, weight_total: true)
        expect(order_item.total_weight).to eq(BigDecimal("2.406"))
      end
    end
  end
end
