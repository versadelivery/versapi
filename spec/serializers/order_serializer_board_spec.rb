require "rails_helper"

RSpec.describe OrderSerializer, ".board" do
  let(:shop) { create(:shop) }
  let!(:orders) { create_list(:order, 3, shop: shop) }

  it "serializes the shop once for the whole list" do
    allow(ReducedShopSerializer).to receive(:new).and_call_original

    described_class.board(Order.where(id: orders.map(&:id)).with_broadcast_includes).serializable_hash.to_json

    expect(ReducedShopSerializer).to have_received(:new).once
  end

  it "keeps the same shop payload on every order" do
    rows = described_class.board(Order.where(id: orders.map(&:id)).with_broadcast_includes).serializable_hash[:data]

    shops = rows.map { |row| row[:attributes][:shop][:data][:id] }
    expect(shops.uniq).to eq([ shop.id.to_s ])
  end

  it "still serializes the shop per order outside of board lists" do
    allow(ReducedShopSerializer).to receive(:new).and_call_original

    described_class.new(orders.first).serializable_hash.to_json

    expect(ReducedShopSerializer).to have_received(:new).once
  end

  # A prévia da taxa na edição do pedido (painel e app) decide o frete grátis por produto com estes campos
  describe "frete grátis do produto no item enxuto" do
    let(:fields) { %i[free_delivery_enabled free_delivery_scope free_delivery_max_distance_km free_delivery_neighborhood_ids] }
    let(:config) { create(:shop_delivery_config, shop: shop) }
    let(:group) { create(:catalog_group, shop: shop) }

    def product(**attributes)
      create(:catalog_item, catalog_group: group, **attributes)
    end

    def board_items
      described_class.board(Order.where(id: orders.map(&:id)).with_broadcast_includes)
                     .serializable_hash[:data].flat_map { |row| row[:attributes][:items].as_json["data"] }
    end

    it "traz os mesmos valores do item completo em cada escopo" do
      neighborhood = config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 5)
      products = [
        product,
        product(free_delivery_enabled: true, free_delivery_scope: "all_areas"),
        product(free_delivery_enabled: true, free_delivery_scope: "max_distance", free_delivery_max_distance_km: 3.5),
        product(free_delivery_enabled: true, free_delivery_scope: "selected_neighborhoods", free_delivery_neighborhood_ids: [ neighborhood.id ])
      ]
      products.each { |item| create(:order_item, order: orders.first, catalog_item: item) }

      summary = board_items.to_h { |item| item.dig("attributes", "catalog_item", "data").values_at("id", "attributes") }

      products.each do |item|
        full = CatalogItemSerializer.new(item.reload).serializable_hash.dig(:data, :attributes).slice(*fields).as_json
        expect(summary[item.id.to_s].slice(*fields.map(&:to_s))).to eq(full)
      end
      expect(summary[products.last.id.to_s]["free_delivery_neighborhood_ids"]).to eq([ neighborhood.id ])
    end

    it "não consulta os bairros por item" do
      orders.each { |order| create(:order_item, order: order, catalog_item: product) }
      queries = 0
      count = ->(*, payload) { queries += 1 if payload[:name] != "SCHEMA" && payload[:sql].include?("catalog_items_free_delivery_neighborhoods") }

      ActiveSupport::Notifications.subscribed(count, "sql.active_record") { board_items }

      expect(queries).to eq(1)
    end
  end
end
