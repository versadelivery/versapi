require "rails_helper"

RSpec.describe "Observações separadas: pedido, entrega e item", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:headers) { { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}" } }
  let(:product) { create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), item_type: :unit, price: 30, price_with_discount: nil) }

  before do
    allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    ShopPaymentConfig.create!(shop: shop, cash: true, cash_pdv: true)
    create(:shop_delivery_config, :fixed, shop: shop, amount: 0, minimum_order_value: 0)
  end

  def json
    JSON.parse(response.body)
  end

  def create_order(**extra)
    post "/orders", headers: headers, as: :json, params: { order: {
      shop_id: shop.id, withdrawal: false, payment_method: "cash", customer_name: "Ana", address: { address: "Rua A", number: "1" },
      observation: "PEDIDO sem talher", delivery_observation: "ENTREGA campainha quebrada",
      items: [ { catalog_item_id: product.id, quantity: 1, observation: "ITEM sem cebola" } ], **extra
    } }
    expect(response).to have_http_status(:created)
    Order.find(json["order_id"])
  end

  def shown(order)
    get "/orders/#{order.id}", headers: headers
    json.dig("data", "attributes").slice("observation", "order_observation", "delivery_observation")
  end

  it "grava cada texto no seu campo e entrega o texto único rotulado para quem só conhece observation" do
    order = create_order

    expect(order).to have_attributes(observation: "PEDIDO sem talher", delivery_observation: "ENTREGA campainha quebrada")
    expect(order.order_items.first.observation).to eq("ITEM sem cebola")
    expect(shown(order)).to eq(
      "observation" => "PEDIDO sem talher\nOBS. DA ENTREGA: ENTREGA campainha quebrada",
      "order_observation" => "PEDIDO sem talher",
      "delivery_observation" => "ENTREGA campainha quebrada"
    )
  end

  it "cliente antigo manda só observation e pedido antigo continua igual" do
    order = create_order(delivery_observation: nil)

    expect(shown(order)).to eq("observation" => "PEDIDO sem talher", "order_observation" => "PEDIDO sem talher", "delivery_observation" => nil)
  end

  it "só espaços vira vazio e texto especial volta como foi escrito" do
    blank = create_order(observation: "  ", delivery_observation: " \n ")
    expect(blank).to have_attributes(observation: nil, delivery_observation: nil)
    expect(shown(blank)["observation"]).to be_nil

    text = "Ação 🍕 <b>x</b>\nlinha 2 #{'a' * 500}"
    expect(shown(create_order(delivery_observation: text))["delivery_observation"]).to eq(text)
  end

  it "não grava a da entrega em retirada, balcão ou mesa" do
    session = create(:table_session, shop: shop, status: :open)

    expect(create_order(withdrawal: true).delivery_observation).to be_nil
    expect(create_order(withdrawal: true, table_session_id: session.id).delivery_observation).to be_nil
  end

  it "pedido trocado para retirada esconde a da entrega em todas as saídas, sem perder o texto" do
    order = create_order
    order.update!(withdrawal: true)

    expect(shown(order)).to eq("observation" => "PEDIDO sem talher", "order_observation" => "PEDIDO sem talher", "delivery_observation" => nil)
    expect(DeliveryOrderSerializer.new(order).serializable_hash.dig(:data, :attributes, :delivery_observation)).to be_nil

    order.update!(withdrawal: false)
    expect(shown(order)["delivery_observation"]).to eq("ENTREGA campainha quebrada")
  end

  it "entregador recebe as três" do
    attributes = DeliveryOrderSerializer.new(create_order).serializable_hash.dig(:data, :attributes)

    expect(attributes).to include(order_observation: "PEDIDO sem talher", delivery_observation: "ENTREGA campainha quebrada")
    expect(attributes[:observation].scan("campainha").size).to eq(1)
    expect(attributes[:items].first[:observation]).to eq("ITEM sem cebola")
  end

  it "cliente antigo grava de volta o texto lido sem misturar nem duplicar" do
    order = create_order

    patch "/orders/#{order.id}", headers: headers, as: :json, params: { order: { observation: shown(order)["observation"] } }

    expect(response).to have_http_status(:ok)
    expect(order.reload).to have_attributes(observation: "PEDIDO sem talher", delivery_observation: "ENTREGA campainha quebrada")
  end

  it "edita e limpa cada uma sem tocar na outra" do
    order = create_order

    patch "/orders/#{order.id}", headers: headers, as: :json, params: { order: { delivery_observation: "portão azul" } }
    expect(order.reload).to have_attributes(observation: "PEDIDO sem talher", delivery_observation: "portão azul")

    patch "/orders/#{order.id}", headers: headers, as: :json, params: { order: { delivery_observation: "" } }
    expect(order.reload).to have_attributes(observation: "PEDIDO sem talher", delivery_observation: nil)
  end

  it "link público sem o código não mostra nenhuma" do
    get "/orders/#{create_order.id}"

    expect(response.body).not_to include("talher", "campainha", "cebola")
  end

  it "fila de impressão manda os três campos e o bloco da entrega" do
    order = create_order
    config = shop.shop_printer_config || shop.create_shop_printer_config!
    config.update!(complete_enabled: true, desktop_last_seen_at: Time.current)
    shop.print_jobs.create!(order: order, receipt_mode: "complete", font_size: "medium", source: "manual")

    get "/print_jobs/next", headers: headers, params: { consumer: "desktop" }

    expect(json.dig("receipt_options", "blocks", "delivery_observation", "enabled")).to be(true)
    expect(json.dig("order", "data", "attributes")).to include(
      "observation" => "PEDIDO sem talher\nOBS. DA ENTREGA: ENTREGA campainha quebrada",
      "order_observation" => "PEDIDO sem talher", "delivery_observation" => "ENTREGA campainha quebrada"
    )
  end
end
