require "rails_helper"

# Quantidade x peso: item por unidade multiplica pela quantidade; item por kg com peso de etiqueta não.
RSpec.describe Orders::Organizers::Create, "unit vs weighed items" do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:doce) { create(:catalog_item, catalog_group: group, item_type: :unit, price: 4.5, price_with_discount: nil) }
  let(:frango) do
    create(:catalog_item, catalog_group: group, item_type: :weight_per_kg, price: 11.9, price_with_discount: nil,
                          min_weight: 0.1, max_weight: 10, measure_interval: 0.001)
  end
  let(:staff_id) { create(:user, shop: shop).id }

  before do
    create(:shop_delivery_config, :fixed, shop: shop, amount: 0.0)
    allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    (shop.shop_payment_config || shop.create_shop_payment_config!).update!(cash: true, cash_pdv: true)
  end

  def place(items, staff: false)
    params = ActionController::Parameters.new(shop_id: shop.id, withdrawal: true, payment_method: "cash", items: items).permit!
    described_class.call(customer: customer, created_by_user_id: (staff_id if staff), params: params)
  end

  it "multiplies a unit item by the quantity (2 doces de leite)" do
    order = place([ { catalog_item_id: doce.id, quantity: 2 } ]).order

    expect(order.order_items.first.total_price).to eq(9.0)
    expect(order.total_items_price).to eq(9.0)
  end

  it "keeps the customer estimate per unit: 2 frangos de 1,203 kg" do
    order = place([ { catalog_item_id: frango.id, quantity: 2, weight: 1.203 } ]).order

    expect(order.order_items.first).to have_attributes(weight_total: false, total_price: (11.9 * 1.203 * 2).round(2))
  end

  it "does not multiply a label weight (weight_confirmed) by the quantity" do
    order = place([ { catalog_item_id: frango.id, quantity: 2, weight: 2.406, weight_confirmed: true } ], staff: true).order

    expect(order.order_items.first).to have_attributes(weight_total: true, total_price: (11.9 * 2.406).round(2))
  end

  it "the staff weight adjustment replaces the estimate without doubling it, and a unit line still multiplies" do
    order = place([ { catalog_item_id: frango.id, quantity: 2, weight: 1.203 }, { catalog_item_id: doce.id, quantity: 3 } ]).order
    kg_line = order.order_items.find_by(item_type: :weight_per_kg)
    unit_line = order.order_items.find_by(item_type: :unit)

    Orders::Interactors::EditItems.call!(order: order, params: { items: [ { id: kg_line.id, weight: 2.406 }, { id: unit_line.id, quantity: 4 } ] })

    expect(kg_line.reload.total_price).to eq((11.9 * 2.406).round(2))
    expect(unit_line.reload.total_price).to eq(18.0)
    expect(order.reload.total_items_price).to eq(BigDecimal("28.63") + 18)
  end
end
