require "rails_helper"

RSpec.describe Reports::Interactors::CalculateStatement do
  let(:shop) { create(:shop) }
  let(:day) { Date.new(2026, 3, 10) }
  let(:noon) { Time.zone.local(2026, 3, 10, 12, 0) }

  def make_order(paid_at: noon, payment: :cash, status: :delivered, total: nil, delivery_fee: 0, items: [ [ "Açaí", 2, 10.0 ] ], owner: shop)
    order = create(:order, shop: owner, payment_method: payment, status: status, paid_at: paid_at, delivery_fee: delivery_fee, total_price: 0)
    items.each do |name, qty, price|
      create(:order_item, order: order, name: name, quantity: qty, price: price, total_price: qty * price)
    end
    items_sum = items.sum { |_, q, p| q * p }
    order.update_columns(total_price: total || (items_sum + delivery_fee))
    order
  end

  def run(**opts)
    described_class.call({ shop: shop, date: day.iso8601 }.merge(opts))
  end

  describe "validation" do
    it("fails without shop") { expect(described_class.call(shop: nil, date: day.iso8601)).to be_a_failure }
    it("fails without date") { expect(run(date: nil).error).to match(/Data/) }
    it("fails with blank date") { expect(run(date: "").error).to match(/Data/) }
    it("fails with garbage date") { expect(run(date: "abc").error).to match(/inválidos/) }
    it("fails with impossible date") { expect(run(date: "2026-02-31").error).to match(/inválidos/) }
    it("fails with only start_time") { expect(run(start_time: "08:00").error).to match(/horários/) }
    it("fails with only end_time") { expect(run(end_time: "08:00").error).to match(/horários/) }
    it("fails with 24:00") { expect(run(start_time: "08:00", end_time: "24:00").error).to eq("Horário inválido") }
    it("fails with 12:60") { expect(run(start_time: "08:00", end_time: "12:60").error).to eq("Horário inválido") }
    it("fails with 8:00 (no zero pad)") { expect(run(start_time: "8:00", end_time: "12:00").error).to eq("Horário inválido") }
    it("fails with injection-like time") { expect(run(start_time: "08:00\n", end_time: "12:00").error).to eq("Horário inválido") }
  end

  describe "empty day" do
    it "returns zeroed summary and no items" do
      r = run
      expect(r).to be_a_success
      expect(r.items).to eq([])
      expect(r.summary).to include(order_count: 0, total_revenue: 0, item_revenue: 0, delivery_fees: 0, total_item_quantity: 0)
    end
  end

  describe "payment breakdown" do
    before do
      make_order(payment: :cash, items: [ [ "Açaí", 2, 10.0 ] ])
      make_order(payment: :manual_pix, items: [ [ "Açaí", 1, 10.0 ] ])
      make_order(payment: :asaas_pix, items: [ [ "Açaí", 3, 10.0 ] ])
      make_order(payment: :debit, items: [ [ "Açaí", 1, 10.0 ] ])
      make_order(payment: :credit, items: [ [ "Açaí", 1, 10.0 ] ])
      make_order(payment: :store_credit, items: [ [ "Açaí", 1, 10.0 ] ])
      make_order(payment: :food_voucher, items: [ [ "Açaí", 1, 10.0 ] ])
    end

    it "groups one item across all 7 payment methods, with labels" do
      item = run.items.first
      expect(item[:name]).to eq("Açaí")
      expect(item[:quantity]).to eq(10)
      expect(item[:revenue]).to eq(100)
      by = item[:payments].index_by { |p| p[:method] }
      expect(by.keys).to match_array(%w[cash manual_pix asaas_pix debit credit store_credit food_voucher])
      expect(by["cash"]).to include(label: "Dinheiro", quantity: 2, revenue: 20)
      expect(by["asaas_pix"]).to include(label: "PIX Automático", quantity: 3, revenue: 30)
      expect(item[:payments].sum { |p| p[:revenue] }).to eq(item[:revenue])
    end

    it "summary matches" do
      expect(run.summary).to include(order_count: 7, total_revenue: 100, item_revenue: 100, total_item_quantity: 10)
    end
  end

  describe "filters" do
    it "excludes cancelled orders" do
      make_order(status: :cancelled)
      expect(run.items).to eq([])
      expect(run.summary[:order_count]).to eq(0)
    end

    it "excludes unpaid orders (paid_at nil)" do
      make_order(paid_at: nil)
      expect(run.summary[:order_count]).to eq(0)
    end

    it "excludes other days (day before 23:59:59 and day after 00:00:00)" do
      make_order(paid_at: Time.zone.local(2026, 3, 9, 23, 59, 59))
      make_order(paid_at: Time.zone.local(2026, 3, 11, 0, 0, 0))
      expect(run.summary[:order_count]).to eq(0)
    end

    it "includes day boundaries 00:00:00 and 23:59:59" do
      make_order(paid_at: Time.zone.local(2026, 3, 10, 0, 0, 0))
      make_order(paid_at: Time.zone.local(2026, 3, 10, 23, 59, 59))
      expect(run.summary[:order_count]).to eq(2)
    end

    it "isolates other shops" do
      make_order(owner: create(:shop))
      expect(run.summary[:order_count]).to eq(0)
    end
  end

  describe "shift" do
    before do
      make_order(paid_at: Time.zone.local(2026, 3, 10, 5, 59))
      make_order(paid_at: Time.zone.local(2026, 3, 10, 6, 0))
      make_order(paid_at: Time.zone.local(2026, 3, 10, 12, 30, 59))
      make_order(paid_at: Time.zone.local(2026, 3, 10, 12, 31))
    end

    it "is inclusive of start and of the whole end minute" do
      r = run(start_time: "06:00", end_time: "12:30")
      expect(r.summary[:order_count]).to eq(2)
      expect(r.period).to include(full_day: false, start_time: "06:00", end_time: "12:30")
    end

    it "supports overnight shift (end <= start rolls to next day)" do
      make_order(paid_at: Time.zone.local(2026, 3, 11, 1, 0))
      r = run(start_time: "22:00", end_time: "02:00")
      expect(r.summary[:order_count]).to eq(1)
    end

    it "full_day true when no shift" do
      expect(run.period).to include(full_day: true, start_time: "00:00", end_time: "23:59")
    end
  end

  describe "adjustments" do
    it "distributes order discount proportionally across items, keeping payment" do
      # items 10 + 30 = 40, discount 4 => total 36
      make_order(payment: :credit, items: [ [ "A", 1, 10.0 ], [ "B", 1, 30.0 ] ], total: 36)
      items = run.items.index_by { |i| i[:name] }
      expect(items["A"][:revenue]).to eq(9)
      expect(items["B"][:revenue]).to eq(27)
      expect(items["A"][:payments].first[:method]).to eq("credit")
    end

    it "excludes delivery fee from item revenue but counts in total" do
      make_order(items: [ [ "A", 1, 10.0 ] ], delivery_fee: 5)
      r = run
      expect(r.items.first[:revenue]).to eq(10)
      expect(r.summary).to include(item_revenue: 10, delivery_fees: 5, total_revenue: 15)
    end

    it "handles surcharge (total > items)" do
      make_order(items: [ [ "A", 1, 10.0 ] ], total: 11)
      expect(run.items.first[:revenue]).to eq(11)
    end

    it "sum of item revenue == summary item_revenue (rounding)" do
      make_order(items: [ [ "A", 1, 10.0 ], [ "B", 1, 10.0 ], [ "C", 1, 10.0 ] ], total: 29.99)
      r = run
      expect(r.items.sum { |i| i[:revenue] }.round(2)).to be_within(0.02).of(r.summary[:item_revenue])
    end
  end

  describe "weight items" do
    it "uses weight for kg items and keeps kg and un. of same name separate" do
      o = create(:order, shop: shop, payment_method: :cash, status: :delivered, paid_at: noon, total_price: 40)
      create(:order_item, order: o, name: "Açaí", item_type: :weight_per_kg, weight: 1.25, quantity: 1, price: 30, total_price: 37.5)
      create(:order_item, order: o, name: "Açaí", item_type: :unit, quantity: 1, price: 2.5, total_price: 2.5)
      items = run.items
      expect(items.map { |i| [ i[:name], i[:unit] ] }).to match_array([ [ "Açaí", "kg" ], [ "Açaí", "un." ] ])
      expect(items.find { |i| i[:unit] == "kg" }[:quantity]).to eq(1.25)
    end

    it "uses un. quantity default 1 when quantity nil" do
      o = create(:order, shop: shop, payment_method: :cash, status: :delivered, paid_at: noon, total_price: 10)
      create(:order_item, order: o, name: "X", item_type: :unit, quantity: nil, price: 10, total_price: 10)
      expect(run.items.first[:quantity]).to eq(1)
    end
  end

  describe "payment_method filter" do
    before do
      make_order(payment: :cash, items: [ [ "Açaí", 2, 10.0 ] ])
      make_order(payment: :cash, items: [ [ "Suco", 1, 5.0 ] ], delivery_fee: 3)
      make_order(payment: :manual_pix, items: [ [ "Açaí", 1, 10.0 ] ])
      make_order(payment: :asaas_pix, items: [ [ "Açaí", 3, 10.0 ] ])
      make_order(payment: :credit, items: [ [ "Pizza", 1, 40.0 ] ])
      make_order(payment: :credit, status: :cancelled, items: [ [ "Pizza", 1, 40.0 ] ])
    end

    it "no filter / all / blank return everything" do
      [ {}, { payment_method: "all" }, { payment_method: "" }, { payment_method: "  " }, { payment_method: nil } ].each do |opts|
        r = run(**opts)
        expect(r).to be_a_success
        expect(r.summary[:order_count]).to eq(5)
        expect(r.period[:payment_method]).to eq("all")
      end
    end

    it "cash only: items, summary and payments contain only cash" do
      r = run(payment_method: "cash")
      expect(r.summary).to include(order_count: 2, total_revenue: 28, delivery_fees: 3, item_revenue: 25)
      expect(r.items.map { |i| i[:name] }).to match_array(%w[Açaí Suco])
      expect(r.items.flat_map { |i| i[:payments].map { |p| p[:method] } }.uniq).to eq([ "cash" ])
      expect(r.period[:payment_method]).to eq("cash")
    end

    it "single pix method excludes the other pix" do
      expect(run(payment_method: "manual_pix").summary[:order_count]).to eq(1)
      expect(run(payment_method: "asaas_pix").summary[:total_revenue]).to eq(30)
    end

    it "pix groups manual + automatic, keeping both in the breakdown" do
      r = run(payment_method: "pix")
      expect(r.summary[:order_count]).to eq(2)
      expect(r.items.first[:payments].map { |p| p[:method] }).to match_array(%w[manual_pix asaas_pix])
    end

    it "method with no orders returns empty result, success" do
      r = run(payment_method: "debit")
      expect(r).to be_a_success
      expect(r.items).to eq([])
      expect(r.summary[:order_count]).to eq(0)
    end

    it "payment_methods totals are not affected by the filter and ignore cancelled" do
      [ run, run(payment_method: "cash"), run(payment_method: "debit") ].each do |r|
        by = r.payment_methods.index_by { |m| m[:method] }
        expect(r.payment_methods.map { |m| m[:method] }).to eq(%w[all cash debit credit pix manual_pix asaas_pix store_credit food_voucher split])
        expect(by["all"]).to include(order_count: 5, total_revenue: 108, label: "Todos")
        expect(by["cash"]).to include(order_count: 2, total_revenue: 28, label: "Dinheiro")
        expect(by["pix"]).to include(order_count: 2, total_revenue: 40, label: "PIX (todos)")
        expect(by["credit"]).to include(order_count: 1, total_revenue: 40)
        expect(by["debit"]).to include(order_count: 0, total_revenue: 0)
      end
    end

    it "respects shift together with filter" do
      make_order(payment: :cash, paid_at: Time.zone.local(2026, 3, 10, 20, 0))
      r = run(payment_method: "cash", start_time: "19:00", end_time: "21:00")
      expect(r.summary[:order_count]).to eq(1)
      expect(r.payment_methods.find { |m| m[:method] == "cash" }[:order_count]).to eq(1)
    end

    it "rejects unknown / malicious values" do
      [ "bitcoin", "CASH", "cash,pix", "cash; DROP TABLE orders", "unknown", "0", "1" ].each do |v|
        expect(run(payment_method: v).error).to eq("Forma de pagamento inválida")
      end
    end
  end

  describe "json types" do
    it "returns plain numbers (not BigDecimal strings)" do
      make_order(items: [ [ "A", 1, 10.5 ] ], delivery_fee: 2)
      r = run
      nums = r.summary.values + r.items.flat_map { |i| [ i[:quantity], i[:revenue] ] + i[:payments].flat_map { |p| [ p[:quantity], p[:revenue] ] } }
      expect(nums).to all(be_a(Numeric).and(satisfy { |n| !n.is_a?(BigDecimal) }))
    end
  end

  describe "robustness" do
    it "order with no items: counted in summary, not in items, no crash" do
      o = create(:order, shop: shop, payment_method: :cash, status: :delivered, paid_at: noon, total_price: 20)
      r = run
      expect(r).to be_a_success
      expect(r.items).to eq([])
      expect(r.summary[:order_count]).to eq(1)
      expect(o).to be_persisted
    end

    it "order with nil total_price / delivery_fee does not crash" do
      o = make_order
      o.update_columns(total_price: nil, delivery_fee: nil)
      expect(run).to be_a_success
    end

    it "item with nil total_price does not crash" do
      o = make_order
      o.order_items.reload.first.update_columns(total_price: nil)
      expect(run).to be_a_success
    end

    it "sorts items by revenue desc" do
      make_order(items: [ [ "Barato", 1, 1.0 ], [ "Caro", 1, 99.0 ] ])
      expect(run.items.map { |i| i[:name] }).to eq(%w[Caro Barato])
    end
  end

  describe "payment_groups (extrato por tipo de pagamento)" do
    def group(result, key) = result.payment_groups.find { |g| g[:method] == key }

    it "always returns the 5 main types in order, zeroed when there are no sales" do
      r = run
      expect(r.payment_groups.map { |g| g[:method] }).to eq(%w[cash pix credit debit food_voucher store_credit])
      expect(r.payment_groups).to all(include(order_count: 0, items: [], total_revenue: 0, average_ticket: 0, items_total: 0))
    end

    it "reproduces the example: 7 sales in cash, qty x unit price = total, total and average ticket" do
      7.times { make_order(payment: :cash, items: [ [ "Frango", 1, 11.0 ] ]) }
      make_order(payment: :cash, items: [ [ "Ovos", 2, 17.0 ] ])
      cash = group(run, "cash")
      expect(cash[:order_count]).to eq(8)
      frango = cash[:items].find { |i| i[:name] == "Frango" }
      expect(frango).to include(quantity: 7, unit_price: 11.0, revenue: 77.0)
      expect(cash[:items].find { |i| i[:name] == "Ovos" }).to include(quantity: 2, unit_price: 17.0, revenue: 34.0)
      expect(cash[:items_total]).to eq(111.0)
      expect(cash[:total_revenue]).to eq(111.0)
      expect(cash[:average_ticket]).to eq(13.88)
    end

    it "merges Pix Direto + Pix Automático into one Pix block" do
      make_order(payment: :manual_pix, items: [ [ "Açaí", 1, 10.0 ] ])
      make_order(payment: :asaas_pix, items: [ [ "Açaí", 1, 10.0 ] ])
      pix = group(run, "pix")
      expect(pix).to include(label: "Pix", order_count: 2, total_revenue: 20.0, average_ticket: 10.0)
      expect(pix[:items].first).to include(quantity: 2, unit_price: 10.0)
    end

    it "keeps each payment type isolated and sums back to the summary" do
      make_order(payment: :cash, items: [ [ "A", 1, 10.0 ] ])
      make_order(payment: :debit, items: [ [ "A", 1, 20.0 ] ])
      make_order(payment: :credit, items: [ [ "A", 1, 30.0 ] ])
      make_order(payment: :food_voucher, items: [ [ "A", 1, 40.0 ] ])
      r = run
      expect(group(r, "debit")[:total_revenue]).to eq(20.0)
      expect(r.payment_groups.sum { |g| g[:total_revenue] }).to eq(r.summary[:total_revenue])
      expect(r.payment_groups.sum { |g| g[:order_count] }).to eq(r.summary[:order_count])
    end

    it "always shows fiado (even empty), and counts delivery fee in total but not in items" do
      expect(run.payment_groups.map { |g| g[:method] }).to include("store_credit")
      expect(group(run, "store_credit")).to include(order_count: 0, total_revenue: 0)
      make_order(payment: :store_credit, delivery_fee: 5, items: [ [ "A", 1, 10.0 ] ])
      g = group(run, "store_credit")
      expect(g).to include(label: "Fiado / a receber", items_total: 10.0, delivery_fees: 5.0, total_revenue: 15.0, average_ticket: 15.0)
    end

    it "with a payment filter returns only that block, respecting the shift" do
      make_order(payment: :cash, paid_at: Time.zone.local(2026, 3, 10, 6, 0), items: [ [ "A", 1, 10.0 ] ])
      make_order(payment: :cash, paid_at: Time.zone.local(2026, 3, 10, 15, 0), items: [ [ "A", 1, 10.0 ] ])
      make_order(payment: :debit, paid_at: Time.zone.local(2026, 3, 10, 6, 0), items: [ [ "A", 1, 99.0 ] ])
      r = run(payment_method: "cash", start_time: "05:30", end_time: "11:30")
      expect(r.payment_groups.map { |g| g[:method] }).to eq([ "cash" ])
      expect(r.payment_groups.first).to include(order_count: 1, total_revenue: 10.0)
      expect(run(payment_method: "manual_pix").payment_groups.map { |g| g[:method] }).to eq([ "pix" ])
    end

    it "lists delivery fees discriminated by value (5 x 2,00 and 3 x 3,00)" do
      5.times { make_order(payment: :cash, delivery_fee: 2, items: [ [ "A", 1, 10.0 ] ]) }
      3.times { make_order(payment: :cash, delivery_fee: 3, items: [ [ "A", 1, 10.0 ] ]) }
      make_order(payment: :cash, items: [ [ "A", 1, 10.0 ] ])
      make_order(payment: :manual_pix, delivery_fee: 4, items: [ [ "A", 1, 10.0 ] ])
      g = group(run, "cash")
      expect(g[:delivery_fee_items]).to eq([ { amount: 2.0, count: 5, total: 10.0 }, { amount: 3.0, count: 3, total: 9.0 } ])
      expect(g).to include(delivery_fees: 19.0, total_revenue: 109.0)
      expect(group(run, "pix")[:delivery_fee_items]).to eq([ { amount: 4.0, count: 1, total: 4.0 } ])
      expect(group(run, "debit")[:delivery_fee_items]).to eq([])
    end

    it "uses the weighted average unit price for the same item sold at different prices" do
      make_order(payment: :cash, items: [ [ "Frango", 1, 10.0 ] ])
      make_order(payment: :cash, items: [ [ "Frango", 1, 12.0 ] ])
      expect(group(run, "cash")[:items].first).to include(quantity: 2, unit_price: 11.0, revenue: 22.0)
    end
  end
  describe 'split payment orders' do
    def split_order(parts)
      order = make_order(payment: parts.first.first, items: [ [ 'Frango', 1, parts.sum(&:last) ] ])
      parts.each { |method, amount| order.order_payments.create!(payment_method: method, amount: amount) }
      order
    end

    it 'puts a split order in its own block, with how much came in each method, and keeps it out of the method blocks' do
      make_order(payment: :cash, items: [ [ 'Frango', 1, 10.0 ] ])
      split_order([ [ 'cash', 12.5 ], [ 'credit', 7.5 ] ])

      r = run
      split = r.payment_groups.find { |g| g[:method] == 'split' }
      expect(split).to include(label: 'Dividido (2 formas)', order_count: 1, total_revenue: 20.0)
      expect(split[:payment_breakdown]).to contain_exactly(
        { method: 'cash', label: 'Dinheiro', amount: 12.5 }, { method: 'credit', label: 'Crédito', amount: 7.5 }
      )
      expect(r.payment_groups.find { |g| g[:method] == 'cash' }).to include(order_count: 1, total_revenue: 10.0)
      expect(r.payment_groups.find { |g| g[:method] == 'credit' }).to include(order_count: 0)
      expect(r.summary).to include(order_count: 2, total_revenue: 30.0)
    end

    it 'filters by split' do
      make_order(payment: :cash)
      split_order([ [ 'cash', 5 ], [ 'debit', 5 ] ])

      r = run(payment_method: 'split')
      expect(r.summary[:order_count]).to eq(1)
      expect(r.payment_groups.map { |g| g[:method] }).to eq([ 'split' ])
      expect(run(payment_method: 'cash').summary[:order_count]).to eq(1)
    end
  end
end
