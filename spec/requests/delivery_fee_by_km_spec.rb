require "rails_helper"

# Loja: 0 a 3 km R$ 5, 3 a 7 km R$ 9, 7 a 12 km R$ 15. Cada linha passa pela prévia, pelo site, pelo PDV e pela edição.
RSpec.describe "Taxa por km: frete grátis por faixa, estimativa e confirmação", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:headers) { auth(user) }
  let(:customer) { create(:customer) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:provider) { instance_double(Geo::Providers::Geoapify) }
  let(:point) { { latitude: "-3.70", longitude: "-39.60" } }
  let!(:config) do
    create(:shop_delivery_config, :per_km, shop: shop, minimum_order_value: 0, tiers: [
      { min_km: 0, max_km: 3, amount: 5 }, { min_km: 3, max_km: 7, amount: 9 }, { min_km: 7, max_km: 12, amount: 15 }
    ])
  end

  before do
    allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    ShopPaymentConfig.create!(shop: shop, cash: true, cash_pdv: true, credit: true, credit_pdv: true, allow_split_payment: true)
    allow(Geo::Provider).to receive(:current).and_return(provider)
    route_of(5)
  end

  def auth(user)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}" }
  end

  def json
    JSON.parse(response.body)
  end

  def route_of(km)
    allow(provider).to receive(:route).and_return(Geo::Route.new(distance_km: km, duration_minutes: 10))
  end

  def route_down
    allow(provider).to receive(:route).and_raise(Geo::Providers::Error, "Geo provider respondeu 500")
  end

  def tier_at(min_km)
    config.shop_delivery_distance_tiers.find_by!(min_km: min_km)
  end

  def item(price, **attrs)
    create(:catalog_item, catalog_group: group, item_type: :unit, price: price, price_with_discount: nil, **attrs)
  end

  def quote(total, items: [], **extra)
    post "/delivery_quotes", params: { shop_id: shop.id, items_total: total, catalog_item_ids: items.map(&:id), **point, **extra }
    json["data"]
  end

  def order_payload(product, **extra)
    { shop_id: shop.id, withdrawal: false, payment_method: "cash", customer_name: "Ana", customer_phone: "85999990000",
      address: { address: "Rua A", number: "10", neighborhood: "Centro", **point },
      items: [ { catalog_item_id: product.id, quantity: 1 } ], **extra }
  end

  def create_order(product, as: headers, **extra)
    post "/orders", params: { order: order_payload(product, **extra) }, headers: as, as: :json
    Order.find(json["order_id"]) if response.created?
  end

  # km, mínimo da faixa, mínimo geral, itens, taxa
  [
    [ 5, 50, nil, "49.99", 9 ],
    [ 5, 50, nil, "50.00", 0 ],
    [ 5, 50, 150, "49.99", 9 ],
    [ 5, 50, 150, "50.00", 0 ],
    [ 5, 200, 150, "160.00", 9 ],
    [ 5, 200, 150, "200.00", 0 ],
    [ 2, nil, 150, "149.99", 5 ],
    [ 2, nil, 150, "150.00", 0 ],
    [ 2, nil, nil, "500.00", 5 ],
    [ 2, 0, nil, "50.00", 5 ]
  ].each do |km, tier_minimum, general_minimum, total, fee|
    it "#{km} km, faixa #{tier_minimum.inspect}, geral #{general_minimum.inspect}, itens #{total}: taxa #{fee}" do
      route_of(km)
      config.update!(min_value_free_delivery: general_minimum)
      tier_at(km < 3 ? 0 : 3).update!(min_value_free_delivery: tier_minimum)
      product = item(total.to_d)

      expect(quote(total)["amount"]).to eq(fee)

      site = create_order(product, as: {})
      pdv = create_order(product)
      expect([ site, pdv ].map { |order| (order.total_price * 100).to_i }).to all(eq(((total.to_d + fee) * 100).to_i))
      expect(Orders::DeliveryFeeRescaler.call(order: pdv, new_items_total: total.to_d)).to eq(fee)
    end
  end

  it "usa a faixa certa nos limites: 2,99 e 7,00 pagam, 3,00 é grátis" do
    tier_at(3).update!(min_value_free_delivery: 50)

    { 2.99 => 5, 3.0 => 0, 7.0 => 15 }.each do |km, fee|
      route_of(km)
      expect(quote("60")["amount"]).to eq(fee)
      expect(create_order(item(60)).delivery_fee).to eq(fee)
    end
  end

  it "compara o mínimo com os itens antes do cupom e mantém o grátis por item acima da faixa" do
    tier_at(3).update!(min_value_free_delivery: 50)
    coupon = create(:coupon, shop: shop, discount_type: :percentage, value: 10)
    promo = item(49.99, free_delivery_enabled: true, free_delivery_scope: :all_areas)

    expect(create_order(item(50), coupon_code: coupon.code).total_price).to eq(45)
    expect(quote("49.99", items: [ promo ])).to include("amount" => 0.0, "free_delivery_reason" => "item")
    expect(create_order(promo).total_price).to eq(49.99.to_d)
  end

  it "cobra a taxa em pagamento dividido e a soma das partes fecha" do
    tier_at(3).update!(min_value_free_delivery: 50)

    order = create_order(item(49.99), payments: [ { payment_method: "credit", amount: 30 }, { payment_method: "cash", amount: 28.99 } ])

    expect(order.total_price).to eq(58.99.to_d)
    expect(order.order_payments.sum(:amount)).to eq(58.99.to_d)
  end

  it "recalcula na edição e não muda pedido gravado quando a loja troca o mínimo" do
    tier_at(3).update!(min_value_free_delivery: 50)
    order = create_order(item(30), items: [ { catalog_item_id: item(25).id, quantity: 2 } ])
    expect(order.delivery_fee).to eq(0)

    tier_at(3).update!(min_value_free_delivery: 40)
    expect(order.reload.total_price).to eq(50)
    tier_at(3).update!(min_value_free_delivery: 50)

    line = order.order_items.first
    patch "/orders/#{order.id}/edit", params: { order: { items: [ { id: line.id, quantity: 1 } ] } }, headers: headers, as: :json
    expect(order.reload).to have_attributes(delivery_fee: 9, total_price: 34)

    patch "/orders/#{order.id}/edit", params: { order: { items: [ { id: line.id, quantity: 2 } ] } }, headers: headers, as: :json
    expect(order.reload).to have_attributes(delivery_fee: 0, total_price: 50)
  end

  it "ignora taxa, distância, mínimo e total enviados pelo cliente" do
    order = create_order(item(20), as: {}, delivery_fee: 0, distance_km: 1, total_price: 1, min_value_free_delivery: 1,
                                   address: { address: "Rua A", distance_km: 1, delivery_fee: 0, **point })

    expect(order).to have_attributes(delivery_fee: 9, total_price: 29)
    expect(order.order_address.distance_km).to eq(5)
  end

  it "informa na prévia o mínimo da faixa e o que está valendo" do
    config.update!(min_value_free_delivery: 150)
    tier_at(3).update!(min_value_free_delivery: 50)
    expect(quote("10")).to include("free_delivery_minimum" => 50.0, "estimated" => false,
                                   "tier" => { "min_km" => 3.0, "max_km" => 7.0, "amount" => 9.0, "min_value_free_delivery" => 50.0 })

    route_of(2)
    data = quote("10")
    expect(data["free_delivery_minimum"]).to eq(150.0)
    expect(data["tier"]["min_value_free_delivery"]).to be_nil
  end

  describe "rota indisponível" do
    # Mesma longitude da loja: 3 km ao norte são 3 / 6371 radianos de latitude
    let(:point) { { latitude: (-3.6841324 + (3.0 / 6371 * 180 / Math::PI)).round(7).to_s, longitude: "-39.5851265" } }

    before { route_down }

    it "estima 3 km em linha reta como 3,90 km, igual na prévia e no pedido do cliente" do
      expect(quote("20")).to include("distance_km" => 3.9, "amount" => 9.0, "estimated" => true, "duration_minutes" => nil)

      order = create_order(item(20), as: {})
      expect(order.delivery_fee).to eq(9)
      expect(order.order_address.distance_km).to eq(3.9.to_d)
    end

    it "volta a usar a rota assim que ela responde" do
      expect(quote("20")["estimated"]).to be(true)
      route_of(4.2)
      expect(quote("20")).to include("distance_km" => 4.2, "estimated" => false)
    end

    it "recusa fora da área pela estimativa, sem erro técnico" do
      expect(quote("20", latitude: "-5")).to be_nil
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["error"]).to include("fora da área de entrega")
    end

    it "recusa distância que não cabe no pedido mesmo com última faixa sem limite" do
      tier_at(7).update!(max_km: nil)

      expect(create_order(item(20), address: { address: "Rua A", latitude: "35", longitude: "139" })).to be_nil
      expect(json["error"]).to include("fora da área de entrega")
    end
  end

  describe "taxa mudou entre a prévia e o envio" do
    it "não cria o pedido e devolve a taxa nova; confirmando a nova, cria" do
      product = item(20)
      route_of(8)

      expect { create_order(product, as: {}, expected_delivery_fee: 9) }.not_to change(Order, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json).to include("code" => "DELIVERY_FEE_CHANGED", "delivery_fee" => 15.0, "distance_km" => 8.0, "estimated" => false)
      expect(json["error"]).to include("R$ 15,00")

      expect(create_order(product, as: {}, expected_delivery_fee: 15).total_price).to eq(35)
    end

    it "vale também na rota do cliente logado" do
      token = Auth::Jwt::EncodeToken.call(customer: customer).token
      post "/customers/orders", params: { order: order_payload(item(20), expected_delivery_fee: 1) },
                                headers: { "Authorization" => "Bearer #{token}" }, as: :json
      expect(json["code"]).to eq("DELIVERY_FEE_CHANGED")
    end

    it "aceita quem não manda a taxa vista e ignora o campo na retirada" do
      expect(create_order(item(20)).delivery_fee).to eq(9)
      expect(create_order(item(20), withdrawal: true, expected_delivery_fee: 9).delivery_fee).to eq(0)
    end
  end

  describe "coordenadas inválidas" do
    [ %w[abc -39.6], %w[0 0], %w[91 -39.6], %w[-3.7 181], %w[NaN -39.6], %w[Infinity 1e400] ].each do |latitude, longitude|
      it "recusa #{latitude}, #{longitude} na prévia, no pedido e no endereço aproximado" do
        expect(quote("20", latitude: latitude, longitude: longitude)).to be_nil
        expect(response).to have_http_status(:unprocessable_entity)

        expect(create_order(item(20), as: {}, address: { address: "Rua A", latitude: latitude, longitude: longitude })).to be_nil
        expect(response).to have_http_status(:unprocessable_entity)

        get "/geocoding/reverse", params: { latitude: latitude, longitude: longitude }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(provider).not_to have_received(:route)
      end
    end

    it "não derruba o pedido de loja com taxa fixa" do
      config.update!(delivery_fee_kind: :fixed, amount: 7)

      order = create_order(item(20), address: { address: "Rua A", latitude: "99999", longitude: "x" })

      expect(order.delivery_fee).to eq(7)
      expect(order.order_address.latitude).to be_nil
    end
  end

  describe "salvar faixas" do
    def save_tiers(tiers, as: headers)
      put "/shop_delivery_configs", params: { shop_delivery_config: { distance_tiers: tiers } }, headers: as, as: :json
    end

    let(:old_app_tiers) { [ { min_km: 0, max_km: 3, amount: 6 }, { min_km: 3, max_km: 8, amount: 9 }, { min_km: 8, max_km: 12, amount: 15 } ] }

    before { tier_at(3).update!(min_value_free_delivery: 50) }

    it "app antigo, sem a chave, não apaga o mínimo da faixa de mesmo início" do
      save_tiers(old_app_tiers)

      expect(response).to have_http_status(:ok)
      expect(config.shop_delivery_distance_tiers.ordered.pluck(:amount, :min_value_free_delivery)).to eq([ [ 6, nil ], [ 9, 50 ], [ 15, nil ] ])
    end

    it "grava o valor novo, aceita vírgula e limpa com a chave vazia ou 0" do
      { "50,50" => 50.5.to_d, 80 => 80, "" => nil, nil => nil, 0 => nil }.each do |sent, saved|
        save_tiers([ { min_km: 0, max_km: nil, amount: 5, min_value_free_delivery: sent } ])
        expect(response).to have_http_status(:ok)
        expect(config.shop_delivery_distance_tiers.reload.first.min_value_free_delivery).to eq(saved)
        tier = json.dig("data", "attributes", "shop_delivery_distance_tiers", "data", 0, "attributes")
        expect(tier["min_value_free_delivery"]&.to_d).to eq(saved)
      end
    end

    it "recusa negativo, texto e faixas com buraco, mantendo as salvas" do
      invalid = [ -1, "abc", "1.500,00", "50.005" ].map { |value| [ { min_km: 0, max_km: nil, amount: 5, min_value_free_delivery: value } ] }
      invalid << [ { min_km: 0, max_km: 3, amount: 5, min_value_free_delivery: 50 }, { min_km: 4, max_km: nil, amount: 5, min_value_free_delivery: 50 } ]

      invalid.each do |tiers|
        expect { save_tiers(tiers) }.not_to(change { config.shop_delivery_distance_tiers.reload.ordered.pluck(:id, :min_value_free_delivery) })
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it "não deixa salvar sem permissão nem alcança outra loja" do
      before_save = config.shop_delivery_distance_tiers.ordered.pluck(:id)

      save_tiers(old_app_tiers, as: auth(create(:user, shop: shop, role: :employee, permissions: [ "app.access" ])))
      expect(response).to have_http_status(:forbidden)

      other_shop = create(:shop, approved: true)
      create(:shop_delivery_config, :per_km, shop: other_shop)
      save_tiers(old_app_tiers, as: auth(create(:user, shop: other_shop)))

      expect(config.shop_delivery_distance_tiers.reload.ordered.pluck(:id)).to eq(before_save)
    end
  end
end
