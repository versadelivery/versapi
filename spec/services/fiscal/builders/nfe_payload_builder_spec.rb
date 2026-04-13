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

      it "includes a complete address required by nfe.io" do
        addr = payload[:buyer][:address]
        expect(addr).to be_a(Hash)
        expect(addr[:street]).to be_present
        expect(addr[:state]).to match(/\A[A-Z]{2}\z/)
        expect(addr[:city][:code]).to match(/\A\d{7}\z/)
        expect(addr[:city][:name]).to be_present
        expect(addr[:postalCode]).to match(/\A\d{8}\z/)
        expect(addr[:country]).to eq("BR")
      end

      it "sends a valid CPF as federalTaxNumber when none configured" do
        expect(payload[:buyer][:federalTaxNumber]).to eq(111_444_777_35)
      end
    end

    context "when order has a customer_name" do
      before { order.update!(customer_name: "Maria Silva") }

      it "uses customer_name" do
        expect(payload[:buyer][:name]).to eq("Maria Silva")
      end
    end

    context "when order is withdrawal without order_address" do
      before do
        order.update!(withdrawal: true, customer_name: "João")
        shop.update!(address: "Rua das Flores, 100")
      end

      it "uses shop address context in street line" do
        expect(payload[:buyer][:address][:street]).to include("Retirada no estabelecimento")
        expect(payload[:buyer][:address][:street]).to include(shop.name)
      end
    end

    context "when fiscal config overrides city and postal" do
      before do
        fiscal_config.update!(
          buyer_address_city_ibge_code: "3550308",
          buyer_address_city_name: "São Paulo",
          buyer_address_state: "sp",
          buyer_address_postal_code: "01310-100"
        )
      end

      it "uses configured IBGE, UF and CEP" do
        addr = payload[:buyer][:address]
        expect(addr[:city][:code]).to eq("3550308")
        expect(addr[:city][:name]).to eq("São Paulo")
        expect(addr[:state]).to eq("SP")
        expect(addr[:postalCode]).to eq("01310100")
      end
    end

    context "when fiscal config sets buyer_consumidor_cpf" do
      before { fiscal_config.update!(buyer_consumidor_cpf: "529.982.247-25") }

      it "uses configured CPF as integer" do
        expect(payload[:buyer][:federalTaxNumber]).to eq(529_982_247_25)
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
