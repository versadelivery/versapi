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
end
