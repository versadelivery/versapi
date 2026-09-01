require "rails_helper"

RSpec.describe Geocoding::Client do
  let(:client) { described_class.new }
  let(:mock_connection) { instance_double(Faraday::Connection) }

  before do
    allow(Faraday).to receive(:new).and_return(mock_connection)
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    allow(client).to receive(:sleep) # avoid the real throttle delay slowing down specs
    allow(mock_connection).to receive(:get)
  end

  def stub_search(response_status, response_body)
    allow(mock_connection).to receive(:get).and_return(
      double("response", status: response_status, body: response_body)
    )
  end

  describe "#geocode" do
    it "returns nil immediately for blank text without hitting the connection" do
      expect(client.geocode("")).to be_nil
      expect(mock_connection).not_to have_received(:get)
    end

    context "when Nominatim returns a match" do
      before { stub_search(200, [ { lat: "-23.5505", lon: "-46.6333" } ]) }

      it "returns the parsed coordinates" do
        result = client.geocode("Praça da Sé, São Paulo")
        expect(result).to eq(latitude: -23.5505, longitude: -46.6333)
      end
    end

    context "when Nominatim returns no results" do
      before { stub_search(200, []) }

      it "returns nil" do
        expect(client.geocode("endereço inexistente")).to be_nil
      end
    end

    context "when Nominatim returns a non-200 status" do
      before { stub_search(503, nil) }

      it "returns nil" do
        expect(client.geocode("qualquer coisa")).to be_nil
      end
    end

    context "when the request raises a Faraday error" do
      before { allow(mock_connection).to receive(:get).and_raise(Faraday::TimeoutError) }

      it "captures the exception via Sentry and returns nil" do
        expect(Sentry).to receive(:capture_exception)
        expect(client.geocode("qualquer coisa")).to be_nil
      end
    end

    context "with a near: bias" do
      before { stub_search(200, [ { lat: "-23.56", lon: "-46.64" } ]) }

      it "includes viewbox and bounded params" do
        client.geocode("Rua X, 1", near: { latitude: -23.5505, longitude: -46.6333 })
        expect(mock_connection).to have_received(:get).with(
          "search", hash_including(viewbox: kind_of(String), bounded: 1)
        )
      end
    end

    context "without a near: bias" do
      before { stub_search(200, [ { lat: "-23.56", lon: "-46.64" } ]) }

      it "does not include viewbox/bounded params" do
        client.geocode("Rua X, 1")
        expect(mock_connection).to have_received(:get).with(
          "search", hash_excluding(:viewbox, :bounded)
        )
      end
    end

    it "caches results so a repeated call does not hit the connection again" do
      stub_search(200, [ { lat: "-23.5505", lon: "-46.6333" } ])

      client.geocode("Praça da Sé, São Paulo")
      client.geocode("Praça da Sé, São Paulo")

      expect(mock_connection).to have_received(:get).once
    end
  end

  describe "#search" do
    it "returns an empty array immediately for blank text without hitting the connection" do
      expect(client.search("")).to eq([])
      expect(mock_connection).not_to have_received(:get)
    end

    context "when Nominatim returns matches with a street" do
      before do
        stub_search(200, [
          { lat: "-23.56", lon: "-46.64", address: { road: "Rua das Flores", house_number: "123", suburb: "Centro" } },
          { lat: "-23.57", lon: "-46.65", address: { road: "Rua das Flores", suburb: "Vila Nova" } }
        ])
      end

      it "formats each suggestion the same way as reverse_geocode" do
        result = client.search("Rua das Flores")
        expect(result).to eq(
          [
            { label: "Rua das Flores, 123 - Centro", latitude: -23.56, longitude: -46.64 },
            { label: "Rua das Flores - Vila Nova", latitude: -23.57, longitude: -46.65 }
          ]
        )
      end

      it "requests structured address details and the given limit" do
        client.search("Rua das Flores", limit: 3)
        expect(mock_connection).to have_received(:get).with("search", hash_including(addressdetails: 1, limit: 3))
      end
    end

    context "when a result has no street (e.g. a whole city match)" do
      before { stub_search(200, [ { lat: "-3.68", lon: "-39.58", address: { suburb: "Centro" } } ]) }

      it "filters it out instead of returning a useless suggestion" do
        expect(client.search("Itapajé")).to eq([])
      end
    end

    context "when Nominatim returns no results" do
      before { stub_search(200, []) }

      it "returns an empty array" do
        expect(client.search("endereço inexistente")).to eq([])
      end
    end

    context "when Nominatim returns a non-200 status" do
      before { stub_search(503, nil) }

      it "returns an empty array" do
        expect(client.search("qualquer coisa")).to eq([])
      end
    end

    context "when the request raises a Faraday error" do
      before { allow(mock_connection).to receive(:get).and_raise(Faraday::TimeoutError) }

      it "captures the exception via Sentry and returns an empty array" do
        expect(Sentry).to receive(:capture_exception)
        expect(client.search("qualquer coisa")).to eq([])
      end
    end

    it "caches results so a repeated call does not hit the connection again" do
      stub_search(200, [ { lat: "-23.56", lon: "-46.64", address: { road: "Rua das Flores", suburb: "Centro" } } ])

      client.search("Rua das Flores")
      client.search("Rua das Flores")

      expect(mock_connection).to have_received(:get).once
    end
  end

  describe "#reverse_geocode" do
    it "returns nil immediately for blank coordinates without hitting the connection" do
      expect(client.reverse_geocode(nil, nil)).to be_nil
      expect(mock_connection).not_to have_received(:get)
    end

    context "when Nominatim returns an address" do
      before do
        stub_search(200, { address: { road: "Rua das Flores", house_number: "123", suburb: "Centro" } })
      end

      it "formats the street, number and neighborhood" do
        expect(client.reverse_geocode(-23.56, -46.64)).to eq("Rua das Flores, 123 - Centro")
      end

      it "hits the reverse endpoint with lat/lon params" do
        client.reverse_geocode(-23.56, -46.64)
        expect(mock_connection).to have_received(:get).with(
          "reverse", hash_including(lat: -23.56, lon: -46.64)
        )
      end
    end

    context "when there is no house number" do
      before { stub_search(200, { address: { road: "Rua das Flores", suburb: "Centro" } }) }

      it "omits the number" do
        expect(client.reverse_geocode(-23.56, -46.64)).to eq("Rua das Flores - Centro")
      end
    end

    context "when there is no street (e.g. rural area)" do
      before { stub_search(200, { address: { suburb: "Centro" } }) }

      it "returns nil" do
        expect(client.reverse_geocode(-23.56, -46.64)).to be_nil
      end
    end

    context "when Nominatim returns a non-200 status" do
      before { stub_search(503, nil) }

      it "returns nil" do
        expect(client.reverse_geocode(-23.56, -46.64)).to be_nil
      end
    end

    context "when the request raises a Faraday error" do
      before { allow(mock_connection).to receive(:get).and_raise(Faraday::TimeoutError) }

      it "captures the exception via Sentry and returns nil" do
        expect(Sentry).to receive(:capture_exception)
        expect(client.reverse_geocode(-23.56, -46.64)).to be_nil
      end
    end

    it "caches results so a repeated call does not hit the connection again" do
      stub_search(200, { address: { road: "Rua das Flores", suburb: "Centro" } })

      client.reverse_geocode(-23.56, -46.64)
      client.reverse_geocode(-23.56, -46.64)

      expect(mock_connection).to have_received(:get).once
    end
  end
end
