require "rails_helper"

# Saiu para entrega e Entregue: peso, quantidade, preço e itens não mudam mais; só o pagamento.
RSpec.describe "Order items locked after leaving for delivery" do
  let(:shop) { create(:shop, approved: true) }
  let(:order) { create(:order, shop: shop, status: :ready, payment_method: :cash, withdrawal: false) }
  let!(:item) { create(:order_item, order: order, name: "Frango", quantity: 1, price: 10.0, total_price: 15.0, item_type: :weight_per_kg, weight: 1.5) }

  before { order.update_columns(total_items_price: 15.0, delivery_fee: 0, total_price: 15.0) }

  def edit(params)
    Orders::Organizers::Edit.call(order_id: order.id, shop_id: shop.id, params: params)
  end

  it "still lets the weight and price change while the order is ready" do
    result = edit(items: [ { id: item.id, weight: "2", price: "12" } ])

    expect(result).to be_success
    expect(OrderItem.find(item.id).weight).to eq(2)
  end

  %i[left_for_delivery delivered].each do |status|
    context "when #{status}" do
      before { order.update_columns(status: Order.statuses[status]) }

      {
        "weight" => { items: [ { id: nil, weight: "2" } ] },
        "price" => { items: [ { id: nil, price: "12" } ] },
        "quantity" => { items: [ { id: nil, quantity: 3 } ] },
        "new item" => { new_items: [ { catalog_item_id: 1, quantity: 1 } ] },
        "removal" => { removed_item_ids: [ :item ] }
      }.each do |name, change|
        it "refuses #{name} changes and keeps the item untouched" do
          change = Marshal.load(Marshal.dump(change))
          change[:items]&.each { |entry| entry[:id] = item.id }
          change[:removed_item_ids]&.map! { item.id }
          result = edit(change)

          expect(result).to be_failure
          expect(result.message).to eq(Orders::Interactors::EnsureItemsEditable::MESSAGE)
          fresh = OrderItem.find(item.id)
          expect([ fresh.weight.to_f, fresh.price.to_f, fresh.quantity ]).to eq([ 1.5, 10.0, 1 ])
        end
      end

      it "ignores a client total but still changes the payment and the payment confirmation" do
        result = edit(total: 999, payment_method: "credit", paid_at: true)

        expect(result).to be_success
        order.reload
        expect(order.payment_method).to eq("credit")
        expect(order.paid_at).to be_present
        expect(order.total_price).to eq(15.0)
      end
    end
  end

  it "locks pickup orders once they are delivered" do
    pickup = create(:order, shop: shop, status: :delivered, withdrawal: true)
    entry = create(:order_item, order: pickup, name: "Item", quantity: 1, price: 10.0, total_price: 10.0)

    result = Orders::Organizers::Edit.call(order_id: pickup.id, shop_id: shop.id, params: { items: [ { id: entry.id, quantity: 2 } ] })

    expect(result).to be_failure
  end
end
