require "rails_helper"

RSpec.describe Fiscal::Interactors::IssueFiscalNote do
  let(:shop)          { create(:shop) }
  let(:fiscal_config) { create(:shop_fiscal_config, shop: shop, enabled: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item)  { create(:catalog_item, catalog_group: catalog_group, price: 50.0) }
  let(:order) do
    o = create(:order, shop: shop, payment_method: :cash, total_price: 50.0)
    create(:order_item, order: o, catalog_item: catalog_item, name: "Hamburguer", price: 50.0, quantity: 1, total_price: 50.0)
    o
  end

  def create_billing_config
    shop.create_shop_billing_config!(document: "11.222.333/0001-81", billing_email: "test@test.com")
  end

  def stub_api_success
    allow_any_instance_of(Faraday::Connection).to receive(:post)
      .and_return(instance_double(Faraday::Response, status: 202, body: { id: "nfe_abc123" }))
  end

  def stub_api_failure
    allow_any_instance_of(Faraday::Connection).to receive(:post)
      .and_return(instance_double(Faraday::Response, status: 400, body: { message: "NCM inválido" }))
  end

  context "when fiscal config is disabled" do
    before { create(:shop_fiscal_config, shop: shop, enabled: false) }

    subject(:result) { described_class.call(order: order) }

    it { expect(result.success?).to be false }
    it { expect(result.error).to include("Configuração fiscal ausente") }
  end

  context "when shop has no fiscal config" do
    subject(:result) { described_class.call(order: order) }

    it { expect(result.success?).to be false }
  end

  context "when CNPJ is not configured" do
    before { fiscal_config }  # only fiscal config, no billing_config

    subject(:result) { described_class.call(order: order) }

    it { expect(result.success?).to be false }
    it { expect(result.error).to include("CNPJ não configurado") }
  end

  context "when API call succeeds" do
    before { fiscal_config; create_billing_config; stub_api_success }

    subject(:result) { described_class.call(order: order) }

    it { expect(result.success?).to be true }

    it "creates a FiscalNote with processing status" do
      expect { result }.to change(FiscalNote, :count).by(1)
      note = FiscalNote.last
      expect(note.status).to eq("processing")
      expect(note.provider_id).to eq("nfe_abc123")
    end

    it "returns the fiscal note in context" do
      expect(result.fiscal_note).to be_a(FiscalNote)
    end

    it "does not create duplicate if called twice for same order" do
      described_class.call(order: order)
      expect { described_class.call(order: order) }.not_to change(FiscalNote, :count)
    end
  end

  context "when API call fails" do
    before { fiscal_config; create_billing_config; stub_api_failure }

    subject(:result) { described_class.call(order: order) }

    it { expect(result.success?).to be false }
    it { expect(result.error).to eq("NCM inválido") }

    it "saves the error on the fiscal note" do
      result
      note = FiscalNote.last
      expect(note.status).to eq("error")
      expect(note.error_message).to eq("NCM inválido")
    end
  end
end
