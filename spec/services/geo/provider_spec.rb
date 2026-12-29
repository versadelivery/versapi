require "rails_helper"

RSpec.describe Geo::Provider do
  let(:origin) { [ -3.68, -39.58 ] }
  let(:destination) { [ -3.69, -39.59 ] }

  def respond_with(provider, *responses)
    calls = responses.dup
    client = Faraday.new do |conn|
      conn.response :json, parser_options: { symbolize_names: true }
      conn.adapter(:test) { |stub| stub.get(/.*/) { calls.size > 1 ? calls.shift : calls.first } }
    end
    allow(provider).to receive(:connection).and_return(client)
  end

  def json_response(body, status: 200)
    [ status, { "Content-Type" => "application/json" }, body.to_json ]
  end

  {
    Geo::Providers::Geoapify => { features: [ { properties: { distance: 4200, time: 600 } } ] },
    Geo::Providers::Osm => { routes: [ { distance: 4200, duration: 600 } ] }
  }.each do |klass, success|
    describe klass do
      let(:provider) { klass == Geo::Providers::Geoapify ? klass.new(api_key: "chave") : klass.new }
      let(:incomplete) { success.deep_dup.tap { |body| body.values.first.first.then { |r| (r[:properties] || r).delete(:distance) } } }

      it "avisa erro de rota em 500, corpo vazio, página HTML e rota sem distância" do
        [
          json_response({}, status: 500), json_response({}), [ 200, { "Content-Type" => "text/html" }, "<html>" ],
          [ 200, { "Content-Type" => "application/json" }, "{" ], json_response([]), json_response(incomplete)
        ].each do |response|
          respond_with(provider, response)
          expect { provider.route(origin: origin, destination: destination) }.to raise_error(Geo::Providers::Error)
        end
      end

      it "não guarda a falha: a consulta seguinte já usa a rota" do
        allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
        respond_with(provider, json_response({}, status: 500), json_response(success))

        expect { provider.route(origin: origin, destination: destination) }.to raise_error(Geo::Providers::Error)
        expect(provider.route(origin: origin, destination: destination).distance_km).to eq(4.2)
      end
    end
  end

  it "trata GEO_PROVIDER vazio como não configurado" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("GEO_PROVIDER").and_return("")
    allow(ENV).to receive(:[]).with("GEOAPIFY_API_KEY").and_return(nil)

    expect(described_class.current).to be_a(Geo::Providers::Osm)
  end

  it "sem chave, o Geoapify falha como erro de rota" do
    provider = Geo::Providers::Geoapify.new(api_key: "")
    expect { provider.route(origin: origin, destination: destination) }.to raise_error(Geo::Providers::Error)
  end
end
