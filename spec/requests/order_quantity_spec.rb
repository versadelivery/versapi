require "rails_helper"

module OrderQuantitySetup
  extend ActiveSupport::Concern

  included do
    let(:shop) { create(:shop, approved: true) }
    let(:group) { create(:catalog_group, shop: shop) }
    let(:item) { create(:catalog_item, catalog_group: group, name: "Pizza", price: 20.0, price_with_discount: nil) }
    let(:cheese) do
      create(:catalog_item, catalog_group: group, name: "Queijo", price: 40.0, price_with_discount: nil, item_type: :weight_per_kg)
    end
    # Caro de propósito: 9999 unidades passam do que a coluna de valor guarda
    let(:jewel) { create(:catalog_item, catalog_group: group, name: "Joia", price: 1_000_000, price_with_discount: nil) }
    let(:staff) { create(:user, shop: shop) }
    let(:out_of_range) { "O valor do pedido passou do limite. Confira as quantidades." }
  end
end

RSpec.describe "Quantidade e peso do pedido", type: :request do
  include OrderQuantitySetup

  let!(:config) { create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0) }

  before { allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false) }

  def auth(**who)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(**who).token}" }
  end

  def place(*items, path: "/orders", headers: {})
    post path, params: { order: { shop_id: shop.id, withdrawal: true, payment_method: "cash", items: items } },
         headers: headers, as: :json
  end

  def line(catalog_item, **attributes)
    { catalog_item_id: catalog_item.id, **attributes }
  end

  def saved_rows
    [ Order.count, OrderItem.count, PrintJob.count ]
  end

  def expect_refusal(message, *items, **options)
    before = saved_rows
    place(*items, **options)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to eq(message)
    expect(saved_rows).to eq(before)
  end

  [ 1, 2, "2", 9999 ].each do |quantity|
    it "cria com quantidade #{quantity.inspect}" do
      place(line(item, quantity: quantity))

      expect(response).to have_http_status(:created)
      expect(Order.last.total_price).to eq(20 * quantity.to_i)
    end
  end

  [ 10_000, 99_999_999_999 ].each do |quantity|
    it "recusa quantidade #{quantity} dizendo o máximo" do
      expect_refusal("Quantidade máxima de Pizza: 9999", line(item, quantity: quantity))
    end
  end

  [ 0, -1, "abc", "1e3", nil, "" ].each do |quantity|
    it "recusa quantidade #{quantity.inspect}" do
      expect_refusal("Informe a quantidade de Pizza", line(item, quantity: quantity))
    end
  end

  it "recusa item por unidade sem o campo quantidade" do
    expect_refusal("Informe a quantidade de Pizza", line(item))
  end

  it "recusa quantidade quebrada" do
    expect_refusal("A quantidade de Pizza deve ser um número inteiro", line(item, quantity: 1.5))
  end

  it "conta uma unidade no item por peso sem quantidade" do
    place(line(cheese, weight: 0.5))

    expect(response).to have_http_status(:created)
    expect(Order.last.total_price).to eq(20)
  end

  it "recusa peso que não cabe no banco, do cliente e da equipe" do
    message = "O peso de Queijo passou do limite"

    expect_refusal(message, line(cheese, weight: 99_999_999))
    expect_refusal(message, line(cheese, weight: 99_999_999), headers: auth(user: staff))
  end

  it "recusa em português o valor que não cabe no banco, sem deixar pedido pela metade" do
    expect_refusal(out_of_range, line(item, quantity: 1), line(jewel, quantity: 9999))
  end

  it "não cria nada quando só um dos itens é inválido" do
    expect_refusal("Quantidade máxima de Queijo: 9999", line(item, quantity: 1), line(cheese, weight: 1, quantity: 10_000))
  end

  it "vale também para o cliente logado em /customers/orders" do
    headers = auth(customer: create(:customer))

    expect_refusal("Quantidade máxima de Pizza: 9999", line(item, quantity: 10_000), path: "/customers/orders", headers: headers)
    expect_refusal(out_of_range, line(jewel, quantity: 9999), path: "/customers/orders", headers: headers)
  end

  describe "edição" do
    let(:order) { create(:order, shop: shop, total_price: 60, total_items_price: 60, withdrawal: true) }
    let!(:kept) { create(:order_item, order: order, catalog_item: item, name: "Pizza", quantity: 2, price: 20, total_price: 40) }
    let!(:other) { create(:order_item, order: order, catalog_item: item, name: "Pizza", quantity: 1, price: 20, total_price: 20) }
    let(:headers) { auth(user: staff) }

    def edit(changes)
      patch "/orders/#{order.id}/edit", params: { order: changes }, headers: headers, as: :json
    end

    def snapshot
      order.reload
      [ order.total_price, order.total_items_price, order.order_items.order(:id).pluck(:id, :quantity, :weight, :total_price) ]
    end

    def expect_intact(message, changes)
      before = snapshot
      edit(changes)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to eq(message)
      expect(snapshot).to eq(before)
    end

    {
      10_000 => "Quantidade máxima de Pizza: 9999",
      99_999_999_999 => "Quantidade máxima de Pizza: 9999",
      0 => "Informe a quantidade de Pizza",
      -1 => "Informe a quantidade de Pizza",
      "abc" => "Informe a quantidade de Pizza",
      1.5 => "A quantidade de Pizza deve ser um número inteiro"
    }.each do |quantity, message|
      it "recusa #{quantity.inspect} em item que já existe, mesmo junto de uma remoção" do
        expect_intact(message, removed_item_ids: [ other.id ], items: [ { id: kept.id, quantity: quantity } ])
      end

      it "recusa #{quantity.inspect} em item novo" do
        expect_intact(message, removed_item_ids: [ other.id ], new_items: [ line(item, quantity: quantity) ])
      end
    end

    it "recusa item novo por unidade sem quantidade" do
      expect_intact("Informe a quantidade de Pizza", new_items: [ line(item) ])
    end

    it "recusa peso que não cabe no banco, em item novo e no que já existe" do
      weighed = create(:order_item, order: order, catalog_item: cheese, name: "Queijo", item_type: :weight_per_kg,
                                    weight: 1, quantity: 1, price: 40, total_price: 40)

      expect_intact("O peso de Queijo passou do limite", items: [ { id: weighed.id, weight: 99_999_999 } ])
      expect_intact("O peso de Queijo passou do limite", new_items: [ line(cheese, weight: 99_999_999) ])
    end

    it "recusa em português o valor que não cabe no banco" do
      expensive = create(:order_item, order: order, catalog_item: jewel, name: "Joia", quantity: 1, price: 1_000_000, total_price: 1_000_000)

      expect_intact(out_of_range, removed_item_ids: [ other.id ], items: [ { id: expensive.id, quantity: 9999 } ])
      expect_intact(out_of_range, removed_item_ids: [ other.id ], new_items: [ line(jewel, quantity: 9999) ])
    end

    it "salva só a observação, sem mandar quantidade" do
      edit(items: [ { id: kept.id, observation: "sem cebola" } ])

      expect(response).to have_http_status(:ok)
      expect(kept.reload).to have_attributes(observation: "sem cebola", quantity: 2)
    end

    it "aceita quantidade em texto" do
      edit(items: [ { id: kept.id, quantity: "3" } ])

      expect(response).to have_http_status(:ok)
      expect(kept.reload.quantity).to eq(3)
    end
  end
end

RSpec.describe OrderAdminChannel, type: :channel do
  include OrderQuantitySetup

  it "recusa quantidade acima do máximo no edit_order" do
    order = create(:order, shop: shop)
    line = create(:order_item, order: order, catalog_item: item, name: "Pizza", quantity: 2)
    stub_connection current_actor: staff
    subscribe initial: "none"

    subscription.receive({ "event" => "edit_order", "data" => { "id" => order.id, "items" => [ { "id" => line.id, "quantity" => 10_000 } ] } })

    expect(transmissions.last).to include("message" => "Erro ao editar pedido: Quantidade máxima de Pizza: 9999")
    expect(line.reload.quantity).to eq(2)
  end
end
