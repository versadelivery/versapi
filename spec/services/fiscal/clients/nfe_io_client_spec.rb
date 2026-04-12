require "rails_helper"

RSpec.describe Fiscal::Clients::NfeIoClient do
  let(:api_key)    { "test_key" }
  let(:company_id) { "company_123" }
  let(:client)     { described_class.new(api_key: api_key, company_id: company_id) }

  def faraday_response(status:, body:)
    instance_double(Faraday::Response, status: status, body: body)
  end

  describe "#issue" do
    context "when API returns 202" do
      before do
        allow_any_instance_of(Faraday::Connection).to receive(:post)
          .and_return(faraday_response(status: 202, body: { id: "nfe_abc" }))
      end

      it "returns success with data" do
        result = client.issue({})
        expect(result[:success]).to be true
        expect(result[:data][:id]).to eq("nfe_abc")
      end
    end

    context "when API returns 401" do
      before do
        allow_any_instance_of(Faraday::Connection).to receive(:post)
          .and_return(faraday_response(status: 401, body: {}))
      end

      it "returns failure with message" do
        result = client.issue({})
        expect(result[:success]).to be false
        expect(result[:error]).to eq("API key inválida")
      end
    end

    context "when API returns 400 with error" do
      before do
        allow_any_instance_of(Faraday::Connection).to receive(:post)
          .and_return(faraday_response(status: 400, body: { message: "NCM inválido" }))
      end

      it "returns failure with API error message" do
        result = client.issue({})
        expect(result[:success]).to be false
        expect(result[:error]).to eq("NCM inválido")
      end
    end
  end

  describe "#get_by_id" do
    context "when note exists" do
      before do
        allow_any_instance_of(Faraday::Connection).to receive(:get)
          .and_return(faraday_response(status: 200, body: { id: "nfe_abc", status: "Issued" }))
      end

      it "returns success with note data" do
        result = client.get_by_id("nfe_abc")
        expect(result[:success]).to be true
        expect(result[:data][:status]).to eq("Issued")
      end
    end

    context "when note is not found" do
      before do
        allow_any_instance_of(Faraday::Connection).to receive(:get)
          .and_return(faraday_response(status: 404, body: {}))
      end

      it "returns failure" do
        result = client.get_by_id("missing")
        expect(result[:success]).to be false
        expect(result[:error]).to eq("Nota não encontrada")
      end
    end
  end

  describe "#pdf_url" do
    it "returns correct URL for access key" do
      url = client.pdf_url("44digitkey")
      expect(url).to eq("https://nfe.api.nfe.io/v2/productinvoices/44digitkey.pdf")
    end
  end
end
