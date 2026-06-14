require "rails_helper"

RSpec.describe ShopOrderFlowConfigSerializer do
  let(:shop) { create(:shop) }
  let(:config) { create(:shop_order_flow_config, shop: shop) }
  let(:serializer) { described_class.new(config) }
  let(:serialization) { serializer.serializable_hash }

  it "serializes statuses" do
    expect(serialization[:data][:attributes][:statuses]).to be_a(Array)
  end

  it "includes available_statuses from the constant" do
    expect(serialization[:data][:attributes][:available_statuses]).to eq(ShopOrderFlowConfig::AVAILABLE_STATUSES)
  end

  it "includes active_order_statuses" do
    expect(serialization[:data][:attributes]).to have_key(:active_order_statuses)
  end

  it "returns empty array for active_order_statuses when no orders" do
    expect(serialization[:data][:attributes][:active_order_statuses]).to eq([])
  end
end
