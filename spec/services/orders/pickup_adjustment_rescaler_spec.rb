require "rails_helper"

RSpec.describe Orders::PickupAdjustmentRescaler do
  def config(type: :discount, value_type: :percentage)
    instance_double(
      ShopDeliveryConfig,
      pickup_value_percentage?: value_type == :percentage,
      pickup_adjustment_none?: type == :none
    )
  end

  def order_with(config:, withdrawal: true, amount: -5.0)
    shop = instance_double(Shop, shop_delivery_config: config)
    instance_double(Order, shop: shop, withdrawal?: withdrawal, pickup_adjustment_amount: amount)
  end

  def rescale(order, previous: 100.0, new: 200.0)
    described_class.call(order: order, previous_items_total: previous, new_items_total: new)
  end

  it "keeps the same percentage when the items total changes (discount)" do
    expect(rescale(order_with(config: config), previous: 100.0, new: 78.03)).to eq(-3.9)
  end

  it "keeps the same percentage for a surcharge too" do
    expect(rescale(order_with(config: config(type: :surcharge), amount: 4.0), previous: 100.0, new: 150.0)).to eq(6.0)
  end

  it "scales to zero when the items total goes to zero" do
    expect(rescale(order_with(config: config), previous: 100.0, new: 0)).to eq(0.0)
  end

  it "does not change a fixed adjustment" do
    expect(rescale(order_with(config: config(value_type: :fixed)))).to eq(-5.0)
  end

  it "does not change a delivery order" do
    expect(rescale(order_with(config: config, withdrawal: false))).to eq(-5.0)
  end

  it "does not change an order without adjustment" do
    expect(rescale(order_with(config: config, amount: 0.0))).to eq(0.0)
  end

  it "does not change the adjustment when the shop turned the adjustment off" do
    expect(rescale(order_with(config: config(type: :none)))).to eq(-5.0)
  end

  it "does not change the adjustment when the shop has no delivery config" do
    expect(rescale(order_with(config: nil))).to eq(-5.0)
  end

  it "does not divide by a zero previous total" do
    expect(rescale(order_with(config: config), previous: 0, new: 50.0)).to eq(-5.0)
  end
end
