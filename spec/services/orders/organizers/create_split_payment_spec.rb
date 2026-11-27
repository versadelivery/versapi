require "rails_helper"

RSpec.describe Orders::Organizers::Create, "payment rules" do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:item) { create(:catalog_item, catalog_group: group, price: 20.0, price_with_discount: nil) }
  let(:staff_id) { create(:user, shop: shop).id }
  let(:config) { shop.shop_payment_config || shop.create_shop_payment_config! }

  before do
    create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0)
    allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    config
  end

  def place(payment_method: "cash", payments: nil, staff: false)
    attrs = { shop_id: shop.id, withdrawal: true, payment_method: payment_method, items: [ { catalog_item_id: item.id, quantity: 1 } ] }
    attrs[:payments] = payments if payments
    described_class.call(customer: customer, created_by_user_id: (staff_id if staff), params: ActionController::Parameters.new(attrs).permit!)
  end

  describe "visibility per channel" do
    it "hides from the site a method that is only on in the PDV (fiado in the PDV, not on the site)" do
      config.update!(store_credit: false, store_credit_pdv: true)

      site = place(payment_method: "store_credit")
      expect(site).to be_failure
      expect(site.error).to eq("Forma de pagamento indisponível")
      expect(place(payment_method: "store_credit", staff: true)).to be_success
    end

    it "hides from the PDV a method that is only on for the site" do
      config.update!(cash: true, cash_pdv: false)

      expect(place(payment_method: "cash", staff: true)).to be_failure
      expect(place(payment_method: "cash")).to be_success
    end

    it "does not create an order when the method is refused" do
      config.update!(credit: false)
      expect { place(payment_method: "credit") }.not_to change(Order, :count)
    end
  end

  describe "split payment" do
    before { config.update!(allow_split_payment: true, cash: true, cash_pdv: true, credit: true, credit_pdv: true) }

    let(:split) { [ { payment_method: "cash", amount: "12.50" }, { payment_method: "credit", amount: "7.50" } ] }

    it "saves both parts, uses the first as the main method" do
      result = place(payments: split)

      expect(result).to be_success
      order = result.order.reload
      expect(order.payment_method).to eq("cash")
      expect(order.order_payments.map { |p| [ p.payment_method, p.amount.to_f ] }).to contain_exactly([ "cash", 12.5 ], [ "credit", 7.5 ])
    end

    it "accepts a comma as decimal separator" do
      result = place(payments: [ { payment_method: "cash", amount: "12,50" }, { payment_method: "credit", amount: "7,50" } ])
      expect(result).to be_success
    end

    it "is refused when the shop does not offer it" do
      config.update!(allow_split_payment: false)
      result = place(payments: split)

      expect(result).to be_failure
      expect(result.error).to eq("Esta loja não aceita pagamento dividido")
    end

    it "is refused when the sum is not the order total, and leaves no order behind" do
      result = nil
      expect { result = place(payments: [ { payment_method: "cash", amount: "10" }, { payment_method: "credit", amount: "7" } ]) }.not_to change(Order, :count)
      expect(result.error).to eq("A soma dos pagamentos precisa ser igual ao total do pedido")
    end

    it "needs exactly 2 different methods" do
      expect(place(payments: [ split.first ])).to be_failure
      expect(place(payments: [ split.first, split.first ])).to be_failure
      expect(place(payments: split + [ { payment_method: "debit", amount: "1" } ])).to be_failure
    end

    it "refuses fiado and automatic pix inside a split" do
      config.update!(store_credit: true, store_credit_pdv: true)
      result = place(payments: [ { payment_method: "cash", amount: "10" }, { payment_method: "store_credit", amount: "10" } ])

      expect(result.error).to eq("Esta forma de pagamento não pode ser dividida")
    end

    it "refuses a method that is off in the channel" do
      config.update!(credit: false)
      expect(place(payments: split)).to be_failure
    end

    it "refuses zero or negative amounts" do
      expect(place(payments: [ { payment_method: "cash", amount: "20" }, { payment_method: "credit", amount: "0" } ])).to be_failure
      expect(place(payments: [ { payment_method: "cash", amount: "25" }, { payment_method: "credit", amount: "-5" } ])).to be_failure
    end

    it "applies each method own adjustment to its part (percent follows the share, fixed is charged once)" do
      config.update!(cash_adjustment_type: :discount, cash_adjustment_value: 10, cash_value_type: :percentage,
                     credit_adjustment_type: :surcharge, credit_adjustment_value: 2, credit_value_type: :fixed)
      result = place(payments: split)

      order = result.order.reload
      expect(order.payment_adjustment_amount).to eq(0.75) # -1.25 (10% of 12.50) + 2.00
      expect(order.total_price).to eq(20.75)
      expect(order.order_payments.map { |p| [ p.payment_method, p.amount.to_f, p.adjustment_amount.to_f ] })
        .to contain_exactly([ "cash", 11.25, -1.25 ], [ "credit", 9.5, 2.0 ])
      expect(order.order_payments.sum(:amount)).to eq(order.total_price)
    end

    it "still needs the parts to add up to the order value without adjustments" do
      config.update!(cash_adjustment_type: :discount, cash_adjustment_value: 10, cash_value_type: :percentage)
      result = place(payments: [ { payment_method: "cash", amount: "11.25" }, { payment_method: "credit", amount: "7.50" } ])

      expect(result.error).to eq("A soma dos pagamentos precisa ser igual ao total do pedido")
    end
  end

  describe "cash register for a split order" do
    let(:register) { create(:cash_register, shop: shop) }

    before do
      config.update!(allow_split_payment: true)
      register
    end

    it "books one entry per method with its own amount, and reverses each on cancel" do
      order = place(payments: [ { payment_method: "cash", amount: "12.50" }, { payment_method: "credit", amount: "7.50" } ]).order
      order.update!(paid_at: Time.current)

      entries = register.cash_register_transactions.where(kind: %i[order_cash order_credit])
      expect(entries.map { |t| [ t.kind, t.amount.to_f ] }).to contain_exactly([ "order_cash", 12.5 ], [ "order_credit", 7.5 ])

      order.update!(status: :cancelled)
      expect(register.cash_register_transactions.where(kind: :order_canceled).map { |t| t.amount.to_f }).to contain_exactly(12.5, 7.5)
    end
  end
end
