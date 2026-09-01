require "rails_helper"

RSpec.describe Geocoding::ViaCepClient do
  let(:client) { described_class.new }
  let(:mock_connection) { instance_double(Faraday::Connection) }

  before do
    allow(Faraday).to receive(:new).and_return(mock_connection)
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
  end

  def stub_get(response_status, response_body)
    allow(mock_connection).to receive(:get).and_return(
      double("response", status: response_status, body: response_body)
    )
  end

  describe "#lookup" do
    it "returns nil for a CEP that isn't 8 digits, without hitting the connection" do
      allow(mock_connection).to receive(:get)
      expect(client.lookup("123")).to be_nil
      expect(mock_connection).not_to have_received(:get)
    end

    it "accepts a CEP formatted with a dash" do
      stub_get(200, { logradouro: "Rua das Flores", bairro: "Centro", localidade: "São Paulo", uf: "SP" })
      client.lookup("01310-100")
      expect(mock_connection).to have_received(:get).with("ws/01310100/json/")
    end

    context "when ViaCEP finds the CEP" do
      before { stub_get(200, { logradouro: "Rua das Flores", bairro: "Centro", localidade: "São Paulo", uf: "SP" }) }

      it "returns the parsed address" do
        expect(client.lookup("01310100")).to eq(
          address: "Rua das Flores", neighborhood: "Centro", city: "São Paulo", state: "SP"
        )
      end
    end

    context "when ViaCEP does not find the CEP" do
      before { stub_get(200, { erro: true }) }

      it "returns nil" do
        expect(client.lookup("00000000")).to be_nil
      end
    end

    context "when ViaCEP returns a non-200 status" do
      before { stub_get(503, nil) }

      it "returns nil" do
        expect(client.lookup("01310100")).to be_nil
      end
    end

    context "when the request raises a Faraday error" do
      before { allow(mock_connection).to receive(:get).and_raise(Faraday::TimeoutError) }

      it "captures the exception via Sentry and returns nil" do
        expect(Sentry).to receive(:capture_exception)
        expect(client.lookup("01310100")).to be_nil
      end
    end

    it "caches results so a repeated call does not hit the connection again" do
      stub_get(200, { logradouro: "Rua das Flores", bairro: "Centro", localidade: "São Paulo", uf: "SP" })

      client.lookup("01310100")
      client.lookup("01310100")

      expect(mock_connection).to have_received(:get).once
    end
  end
end
