require "rails_helper"

# Pronto, Saiu para entrega e Entregue: peso, quantidade, preço e itens não mudam mais; só o pagamento.
RSpec.describe "Order items locked from ready onwards" do
  let(:shop) { create(:shop, approved: true) }
  let(:order) { create(:order, shop: shop, status: :in_preparation, payment_method: :cash, withdrawal: false) }
  let!(:item) { create(:order_item, order: order, name: "Frango", quantity: 1, price: 10.0, total_price: 15.0, item_type: :weight_per_kg, weight: 1.5) }

  before { order.update_columns(total_items_price: 15.0, delivery_fee: 0, total_price: 15.0) }

  def edit(params)
    Orders::Organizers::Edit.call(order_id: order.id, shop_id: shop.id, params: params)
  end

  it "still lets the weight and price change while the order is being prepared" do
    result = edit(items: [ { id: item.id, weight: "2", price: "12" } ])

    expect(result).to be_success
    expect(OrderItem.find(item.id).weight).to eq(2)
  end

  %i[ready left_for_delivery delivered].each do |status|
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

  %i[ready left_for_delivery delivered].each do |status|
    context "when #{status}, through the other write paths" do
      before { order.update_columns(status: Order.statuses[status]) }

      it "refuses item price and total on the Update organizer (websocket update_order)" do
        result = Orders::Organizers::Update.call(order_id: order.id, shop_id: shop.id, params: { items: { item.id.to_s => { price: "1" } } })

        expect(result).to be_failure
        expect(OrderItem.find(item.id).price.to_f).to eq(10.0)
      end

      it "ignores a free total on the Update organizer" do
        Orders::Organizers::Update.call(order_id: order.id, shop_id: shop.id, params: { total: 1, observation: "x" })

        expect(order.reload.total_price).to eq(15.0)
      end

      it "still lets the Update organizer change payment confirmation" do
        result = Orders::Organizers::Update.call(order_id: order.id, shop_id: shop.id, params: { paid_at: true })

        expect(result).to be_success
        expect(order.reload.paid_at).to be_present
      end

      it "refuses to change or destroy an item straight on the model" do
        expect(item.update(weight: 9)).to be(false)
        expect(item.update(price: 1)).to be(false)
        expect(OrderItem.find(item.id).weight.to_f).to eq(1.5)
        expect(item.reload.destroy).to be(false)
        expect(OrderItem.exists?(item.id)).to be(true)
      end

      it "still allows editing the note and destroying the whole order" do
        expect(item.update(observation: "sem sal")).to be(true)
        expect { Order.find(order.id).destroy }.to change(OrderItem, :count).by(-1)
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
