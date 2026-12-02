require "rails_helper"

# Entregar direto (pronto -> entregue: retirada/balcão) NÃO paga o pedido; só saiu -> entregue paga sozinho (ver o último grupo).
# Entregar sem sair NÃO paga o pedido: o operador confere o comprovante (ex.: PIX na máquina do entregador) e dá a baixa
# pela edição do pedido. O pedido entregue entra no extrato/relatórios mesmo sem estar pago (Order::REPORT_AT_SQL).
RSpec.describe Order, "delivery and payment are independent" do
  let(:shop) { create(:shop) }
  let(:staff) { create(:user, shop: shop) }

  def deliver(method, **attrs)
    order = create(:order, shop: shop, status: :ready, payment_method: method, paid_at: nil, total_price: 40.0, **attrs)
    order.update!(status: :delivered)
    order.reload
  end

  %w[cash debit credit manual_pix food_voucher store_credit asaas_pix].each do |method|
    it "keeps a delivered #{method} order unpaid (customer order and PDV order)" do
      expect(deliver(method).paid_at).to be_nil
      expect(deliver(method, created_by_user_id: staff.id).paid_at).to be_nil
    end
  end

  it "fills delivered_at so the delivered order lands in the reports" do
    order = deliver("manual_pix")

    expect(order.delivered_at).to be_within(1.minute).of(Time.current)
    expect(Order.reported_between(1.hour.ago, 1.hour.from_now)).to include(order)
  end

  it "keeps the paid_at that was already set" do
    paid = 2.hours.ago.change(usec: 0)
    order = create(:order, shop: shop, status: :ready, payment_method: "cash", paid_at: paid)
    order.update!(status: :delivered)

    expect(order.reload.paid_at).to eq(paid)
  end

  it "is paid only when the operator marks it, and can be unmarked" do
    order = deliver("manual_pix")
    result = Orders::Organizers::Update.call(order_id: order.id, shop_id: shop.id, params: { paid_at: true })
    expect(result).to be_success
    expect(order.reload.paid_at).to be_present

    Orders::Organizers::Update.call(order_id: order.id, shop_id: shop.id, params: { paid_at: false })
    expect(order.reload.paid_at).to be_nil
  end

  it "marks as paid through the order edit (payment status)" do
    order = deliver("manual_pix")
    result = Orders::Organizers::Edit.call(order_id: order.id, shop_id: shop.id, params: { paid_at: true })

    expect(result).to be_success
    expect(order.reload.paid_at).to be_present
  end

  describe "saiu para entrega -> entregue" do
    def deliver_from_route(method)
      order = create(:order, shop: shop, status: :left_for_delivery, payment_method: method, paid_at: nil, total_price: 40.0)
      order.update!(status: :delivered)
      order.reload
    end

    %w[cash debit credit manual_pix food_voucher asaas_pix].each do |method|
      it "marks #{method} as paid" do
        order = deliver_from_route(method)

        expect(order.paid_at).to be_present
        expect(Order.reported_between(1.hour.ago, 1.hour.from_now)).to include(order)
      end
    end

    it "keeps fiado (store_credit) to receive" do
      expect(deliver_from_route("store_credit").paid_at).to be_nil
    end
  end
end
