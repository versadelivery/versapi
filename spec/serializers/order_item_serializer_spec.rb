require "rails_helper"

RSpec.describe OrderItemSerializer do
  let(:order_item) { create(:order_item, item_type: :weight_per_kg, weight: 1.57) }

  def attributes_for(record)
    described_class.new(record).serializable_hash[:data][:attributes]
  end

  it "exposes weight_confirmed, false by default" do
    expect(attributes_for(order_item)).to include(weight: 1.57, weight_confirmed: false)
  end

  it "exposes weight_confirmed when the line was confirmed" do
    order_item.update!(weight_confirmed: true)

    expect(attributes_for(order_item)).to include(weight_confirmed: true)
  end
end
