require "rails_helper"

# Pagamento editável em qualquer status, com acréscimo/desconto por forma, e venda entregue nos relatórios
RSpec.describe "Order payment editing" do
  let(:shop) { create(:shop, approved: true) }
  let(:config) { shop.shop_payment_config || shop.create_shop_payment_config! }
  # Em preparo: os itens ainda mudam (do "Pronto" em diante só o pagamento muda, ver locked_items_spec)
  let(:order) { create(:order, shop: shop, status: :in_preparation, payment_method: :cash, withdrawal: true) }

  before do
    config.update!(allow_split_payment: true, cash_adjustment_type: :discount, cash_adjustment_value: 10, cash_value_type: :percentage,
                   credit_adjustment_type: :surcharge, credit_adjustment_value: 5, credit_value_type: :percentage)
    create(:order_item, order: order, name: "Item", quantity: 1, price: 100.0, total_price: 100.0)
    order.update_columns(total_items_price: 100.0, delivery_fee: 0, total_price: 100.0)
  end

  def edit(params)
    Orders::Organizers::Edit.call(order_id: order.id, shop_id: shop.id, params: params)
  end

  [ :ready, :left_for_delivery, :delivered ].each do |status|
    it "changes a single method in status #{status} and applies its adjustment" do
      order.update_columns(status: Order.statuses[status])
      result = edit(payment_method: "credit")

      expect(result).to be_success
      order.reload
      expect(order.payment_method).to eq("credit")
      expect(order.payment_adjustment_amount).to eq(5)
      expect(order.total_price).to eq(105)
    end
  end

  it "turns a single payment into 2 methods, each with its adjustment" do
    result = edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "60" } ])

    expect(result).to be_success
    order.reload
    expect(order.order_payments.map { |p| [ p.payment_method, p.amount.to_f ] }).to contain_exactly([ "cash", 36.0 ], [ "credit", 63.0 ])
    expect(order.payment_adjustment_amount).to eq(-1)
    expect(order.total_price).to eq(99)
  end

  it "refuses a payment lower than the order value and keeps the order unchanged" do
    result = edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "50" } ])

    expect(result).to be_failure
    expect(result.message).to match(/precisa ser igual ao valor do pedido/)
    expect(order.reload.order_payments).to be_empty
    expect(order.total_price).to eq(100)
  end

  [ :ready, :left_for_delivery, :delivered ].each do |status|
    it "refuses a payment higher than the order value in status #{status}" do
      order.update_columns(status: Order.statuses[status])
      result = edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "70" } ])

      expect(result).to be_failure
      expect(result.message).to match(/precisa ser igual ao valor do pedido/)
      expect(order.reload.order_payments).to be_empty
      expect(order.total_price).to eq(100)
    end
  end

  it "refuses 2 methods when the shop does not accept split payment" do
    config.update!(allow_split_payment: false)
    result = edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "60" } ])

    expect(result).to be_failure
    expect(result.message).to match(/não aceita pagamento dividido/)
    expect(order.reload.order_payments).to be_empty
  end

  it "refuses to change the payment of a cancelled order" do
    order.update_columns(status: Order.statuses[:cancelled])
    result = edit(payment_method: "credit")

    expect(result).to be_failure
    expect(order.reload.payment_method).to eq("cash")
  end

  it "goes back from 2 methods to a single one" do
    edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "60" } ])
    edit(payment_method: "debit")

    order.reload
    expect(order.order_payments).to be_empty
    expect(order.payment_method).to eq("debit")
    expect(order.total_price).to eq(100)
  end

  it "keeps the parts in proportion and refreshes the adjustments when the items change" do
    edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "60" } ])
    item = OrderItem.find_by(order_id: order.id)
    edit(items: [ { id: item.id, quantity: 2 } ])

    order.reload
    expect(order.total_items_price).to eq(200)
    expect(order.order_payments.sum(:amount)).to eq(order.total_price)
    expect(order.order_payments.map { |p| [ p.payment_method, p.amount.to_f ] }).to contain_exactly([ "cash", 72.0 ], [ "credit", 126.0 ])
  end

  it "recalculates the percent adjustment of a single method when the items change" do
    edit(payment_method: "credit")
    edit(items: [ { id: OrderItem.find_by(order_id: order.id).id, quantity: 2 } ])

    expect(order.reload.payment_adjustment_amount).to eq(10)
    expect(order.total_price).to eq(210)
  end

  it "moves the cash register entry of a paid order to the new payment" do
    register = create(:cash_register, shop: shop)
    order.update!(paid_at: Time.current)
    expect(register.cash_register_transactions.where(kind: :order_cash).sum(:amount)).to eq(100)

    edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "60" } ])

    entries = register.cash_register_transactions.where(kind: %i[order_cash order_credit])
    expect(entries.map { |t| [ t.kind, t.amount.to_f ] }).to contain_exactly([ "order_cash", 36.0 ], [ "order_credit", 63.0 ])
  end

  describe "undoing the payment confirmation" do
    it "takes the entry out of the open cash register and books it again on the next confirmation" do
      register = create(:cash_register, shop: shop)
      order.update!(paid_at: Time.current)
      expect(register.cash_register_transactions.where(kind: :order_cash).sum(:amount)).to eq(100)

      edit(paid_at: false)
      expect(order.reload.paid_at).to be_nil
      expect(register.cash_register_transactions.where(kind: :order_cash)).to be_empty

      edit(paid_at: true)
      expect(register.cash_register_transactions.where(kind: :order_cash).sum(:amount)).to eq(100)
    end

    it "takes both parts of a split payment out of the cash register" do
      register = create(:cash_register, shop: shop)
      edit(payments: [ { payment_method: "cash", amount: "40" }, { payment_method: "credit", amount: "60" } ])
      edit(paid_at: true)
      expect(register.cash_register_transactions.where(kind: %i[order_cash order_credit]).count).to eq(2)

      edit(paid_at: false)
      expect(register.cash_register_transactions.where(kind: %i[order_cash order_credit])).to be_empty
    end

    it "books a reversal when the payment was in a register that is already closed" do
      old = create(:cash_register, shop: shop)
      order.update!(paid_at: Time.current)
      old.update_columns(closed_at: Time.current)
      current = create(:cash_register, shop: shop)

      edit(paid_at: false)

      expect(current.cash_register_transactions.where(kind: :order_canceled).sum(:amount)).to eq(100)
    end
  end

  describe "delivered orders in the reports" do
    let(:day) { Date.current }

    it "includes a delivered order that was not paid (fiado) in the statement, by delivery date" do
      order.update_columns(payment_method: Order.payment_methods[:store_credit])
      order.update!(status: :delivered)
      expect(order.reload.paid_at).to be_nil
      expect(order.delivered_at).to be_present

      result = Reports::Interactors::CalculateStatement.call(shop: shop, date: day.iso8601)
      expect(result.summary[:order_count]).to eq(1)
      expect(result.payment_groups.find { |g| g[:method] == "store_credit" }[:order_count]).to eq(1)
    end

    it "does not include an order that is neither paid nor delivered" do
      result = Reports::Interactors::CalculateStatement.call(shop: shop, date: day.iso8601)
      expect(result.summary[:order_count]).to eq(0)
    end

    it "counts a delivered unpaid order in the sales reports" do
      order.update_columns(payment_method: Order.payment_methods[:store_credit])
      order.update!(status: :delivered)

      result = Reports::Interactors::CalculateSalesByPeriod.call(shop: shop, start_date: day.iso8601, end_date: day.iso8601)
      expect(result.data[:current_period][:total_orders]).to eq(1)
    end
  end

  describe "counter sale created already delivered and paid" do
    let(:group) { create(:catalog_group, shop: shop) }
    let(:item) { create(:catalog_item, catalog_group: group, price: 20.0, price_with_discount: nil) }
    let(:staff_id) { create(:user, shop: shop).id }

    before do
      create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0)
      allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    end

    def place(withdrawal: true, staff: staff_id, **extra)
      attrs = { shop_id: shop.id, withdrawal: withdrawal, payment_method: "cash", items: [ { catalog_item_id: item.id, quantity: 1 } ] }.merge(extra)
      Orders::Organizers::Create.call(customer: nil, created_by_user_id: staff, params: ActionController::Parameters.new(attrs).permit!)
    end

    it "marks delivered and paid on request" do
      created = place(delivered: true, paid: true).order.reload
      expect(created).to be_delivered
      expect(created.paid_at).to be_present
      expect(created.delivered_at).to be_present
    end

    it "delivered without paid stays unpaid even for cash" do
      created = place(delivered: true).order.reload
      expect(created).to be_delivered
      expect(created.paid_at).to be_nil
    end

    it "paid only keeps the normal flow" do
      created = place(paid: true).order.reload
      expect(created).not_to be_delivered
      expect(created.paid_at).to be_present
    end

    it "ignores the flags for delivery orders and for the site" do
      expect(place(delivered: true, paid: true, withdrawal: false, address: { address: "Rua A", number: "1", neighborhood: "Centro" }).order.reload).not_to be_delivered
      expect(place(delivered: true, paid: true, staff: nil).order.reload).not_to be_delivered
    end
  end
end
