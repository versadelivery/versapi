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

  describe "autocomplete regional e restrito ao Brasil" do
    it "OSM envia bbox regional ao redor do bias e descarta resultados de fora do Brasil" do
      provider = Geo::Providers::Osm.new
      requests = []
      client = Faraday.new do |conn|
        conn.response :json, parser_options: { symbolize_names: true }
        conn.adapter(:test) do |stub|
          stub.get("/api") do |env|
            requests << Rack::Utils.parse_nested_query(env.url.query)
            json_response({
              features: [
                { properties: { name: "Isa", state: "Sokoto", countrycode: "NG" }, geometry: { coordinates: [ 6.4, 13.2 ] } },
                { properties: { street: "Rua Major Barreto", city: "Itapajé", state: "Ceará", countrycode: "BR" }, geometry: { coordinates: [ -39.58, -3.68 ] } }
              ]
            })
          end
        end
      end
      allow(provider).to receive(:connection).and_return(client)

      places = provider.autocomplete(text: "Major", bias: [ -3.68, -39.58 ])

      expect(requests.size).to eq(1)
      expect(requests.first["bbox"]).to be_present
      expect(requests.first["bbox"]).not_to eq(Geo::Providers::Base::BRAZIL_BBOX.join(","))
      expect(places.map(&:label)).to eq([ "Rua Major Barreto, Itapajé, Ceará" ])
    end

    it "OSM faz fallback restrito ao Brasil quando o bbox local não encontra resultados" do
      provider = Geo::Providers::Osm.new
      requests = []
      client = Faraday.new do |conn|
        conn.response :json, parser_options: { symbolize_names: true }
        conn.adapter(:test) do |stub|
          stub.get("/api") do |env|
            requests << Rack::Utils.parse_nested_query(env.url.query)
            if requests.size == 1
              json_response({ features: [] })
            else
              json_response({
                features: [
                  { properties: { name: "Rua Brasil", city: "Fortaleza", state: "Ceará", countrycode: "BR" }, geometry: { coordinates: [ -38.52, -3.73 ] } }
                ]
              })
            end
          end
        end
      end
      allow(provider).to receive(:connection).and_return(client)

      places = provider.autocomplete(text: "Rua Brasil", bias: [ -3.68, -39.58 ])

      expect(requests.size).to eq(2)
      expect(requests.last["bbox"]).to eq(Geo::Providers::Base::BRAZIL_BBOX.join(","))
      expect(places.map(&:city)).to eq([ "Fortaleza" ])
    end

    it "Geoapify prioriza rect regional e faz fallback para countrycode:br" do
      provider = Geo::Providers::Geoapify.new(api_key: "chave")
      requests = []
      client = Faraday.new do |conn|
        conn.response :json, parser_options: { symbolize_names: true }
        conn.adapter(:test) do |stub|
          stub.get("/v1/geocode/autocomplete") do |env|
            requests << Rack::Utils.parse_nested_query(env.url.query)
            if requests.size == 1
              json_response({ results: [] })
            else
              json_response({
                results: [
                  { street: "Av. Bezerra de Menezes", city: "Fortaleza", state: "Ceará", country_code: "br", lat: -3.73, lon: -38.56 }
                ]
              })
            end
          end
        end
      end
      allow(provider).to receive(:connection).and_return(client)

      places = provider.autocomplete(text: "Bezerra", bias: [ -3.73, -38.56 ])

      expect(requests.size).to eq(2)
      expect(requests.first["filter"]).to start_with("rect:")
      expect(requests.last["filter"]).to eq("countrycode:br")
      expect(places.map(&:city)).to eq([ "Fortaleza" ])
    end
  end
end
