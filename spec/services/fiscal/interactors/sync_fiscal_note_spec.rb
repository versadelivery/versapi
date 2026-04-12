require "rails_helper"

RSpec.describe Fiscal::Interactors::SyncFiscalNote do
  let(:shop)          { create(:shop) }
  let(:fiscal_config) { create(:shop_fiscal_config, shop: shop) }
  let(:order)         { create(:order, shop: shop) }
  let(:note)          { create(:fiscal_note, :processing, shop: shop, order: order) }

  subject(:result) { described_class.call(fiscal_note: note) }

  before { fiscal_config }

  def stub_get(response_body)
    allow_any_instance_of(Faraday::Connection).to receive(:get)
      .and_return(instance_double(Faraday::Response, status: 200, body: response_body))
  end

  context "when provider returns Issued" do
    before do
      stub_get(
        id: note.provider_id, status: "Issued",
        issuedOn: "2026-04-11T10:00:00Z",
        nfe: { number: "000000001", serie: "1",
               accessKey: "35240101234567890001550010000000011000000011" }
      )
    end

    it { expect(result.success?).to be true }

    it "updates fiscal note to issued" do
      result
      expect(note.reload.status).to eq("issued")
      expect(note.nfe_number).to eq("000000001")
      expect(note.access_key).to eq("35240101234567890001550010000000011000000011")
      expect(note.pdf_url).to include("35240101234567890001550010000000011000000011.pdf")
    end
  end

  context "when provider returns Error" do
    before { stub_get(id: note.provider_id, status: "Error", nfe: {}) }

    it "updates fiscal note to error" do
      result
      expect(note.reload.status).to eq("error")
    end
  end

  context "when provider returns WaitingCalculateTaxes" do
    before { stub_get(id: note.provider_id, status: "WaitingCalculateTaxes", nfe: {}) }

    it "keeps fiscal note as processing" do
      result
      expect(note.reload.status).to eq("processing")
    end
  end

  context "when API call fails" do
    before do
      allow_any_instance_of(Faraday::Connection).to receive(:get)
        .and_return(instance_double(Faraday::Response, status: 404, body: {}))
    end

    it { expect(result.success?).to be false }
  end
end
