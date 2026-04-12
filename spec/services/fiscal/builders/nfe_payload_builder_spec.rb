require "rails_helper"

RSpec.describe Fiscal::Builders::NfePayloadBuilder do
  let(:shop)           { create(:shop) }
  let(:fiscal_config)  { create(:shop_fiscal_config, shop: shop, tax_regime: :simples_nacional) }
  let(:billing_config) { shop.create_shop_billing_config!(document: "11.222.333/0001-81", billing_email: "test@test.com") }
  let(:catalog_group)  { create(:catalog_group, shop: shop) }
  let(:catalog_item)   { create(:catalog_item, catalog_group: catalog_group, price: 50.0) }
  let(:order) do
    o = create(:order, shop: shop, payment_method: :cash, total_price: 50.0)
    create(:order_item, order: o, catalog_item: catalog_item, name: "Hamburguer", price: 50.0, quantity: 1, total_price: 50.0)
    o
  end

  subject(:payload) do
    described_class.call(order: order, fiscal_config: fiscal_config, billing_config: billing_config)
  end

  it "sets operationType to Outgoing" do
    expect(payload[:operationType]).to eq("Outgoing")
  end

  it "sets consumerType to FinalConsumer" do
    expect(payload[:consumerType]).to eq("FinalConsumer")
  end

  describe "buyer" do
    context "when order has no customer" do
      it "defaults name to Consumidor Final" do
        expect(payload[:buyer][:name]).to eq("Consumidor Final")
      end

      it "sets type to NaturalPerson" do
        expect(payload[:buyer][:type]).to eq("NaturalPerson")
      end
    end

    context "when order has a customer_name" do
      before { order.update!(customer_name: "Maria Silva") }

      it "uses customer_name" do
        expect(payload[:buyer][:name]).to eq("Maria Silva")
      end
    end
  end

  describe "items" do
    it "builds one item per order_item" do
      expect(payload[:items].length).to eq(1)
    end

    it "sets description from order_item name" do
      expect(payload[:items][0][:description]).to eq("Hamburguer")
    end

    it "sets unitAmount from order_item price" do
      expect(payload[:items][0][:unitAmount]).to eq(50.0)
    end

    it "sets cfop 5102" do
      expect(payload[:items][0][:cfop]).to eq(5102)
    end

    it "sets ncm from fiscal_config" do
      expect(payload[:items][0][:ncm]).to eq("21069090")
    end
  end

  describe "payment method mapping" do
    {
      cash: "Cash", debit: "DebitCard", credit: "CreditCard",
      manual_pix: "InstantPayment", asaas_pix: "InstantPayment"
    }.each do |method, expected|
      it "maps #{method} to #{expected}" do
        o = create(:order, shop: shop, payment_method: method, total_price: 10.0)
        create(:order_item, order: o, catalog_item: catalog_item, name: "X", price: 10.0, quantity: 1, total_price: 10.0)
        result = described_class.call(order: o, fiscal_config: fiscal_config, billing_config: billing_config)
        expect(result.dig(:payment, 0, :paymentDetail, 0, :method)).to eq(expected)
      end
    end
  end

  describe "tax — simples_nacional" do
    it "uses csosn 102" do
      expect(payload.dig(:items, 0, :tax, :icms, :csosn)).to eq("102")
    end

    it "uses PIS cst 07 (isento)" do
      expect(payload.dig(:items, 0, :tax, :pis, :cst)).to eq("07")
    end

    it "uses COFINS cst 07 (isento)" do
      expect(payload.dig(:items, 0, :tax, :cofins, :cst)).to eq("07")
    end
  end

  describe "tax — lucro_presumido" do
    let(:fiscal_config) { create(:shop_fiscal_config, shop: shop, tax_regime: :lucro_presumido) }

    it "uses ICMS cst 00" do
      expect(payload.dig(:items, 0, :tax, :icms, :cst)).to eq("00")
    end

    it "does not use csosn" do
      expect(payload.dig(:items, 0, :tax, :icms)).not_to have_key(:csosn)
    end
  end
end
