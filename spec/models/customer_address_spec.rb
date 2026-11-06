require "rails_helper"

RSpec.describe CustomerAddress, type: :model do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }

  def build_address(attrs = {})
    described_class.new({ customer: customer, shop: shop, address: "Rua A", number: "10", neighborhood: "Centro" }.merge(attrs))
  end

  it "requires an address" do
    expect(build_address(address: " ")).not_to be_valid
  end

  it "keeps a single default per customer and shop" do
    first = build_address(is_default: true).tap(&:save!)
    second = build_address(address: "Rua B", is_default: true).tap(&:save!)

    expect(first.reload.is_default).to be false
    expect(second.reload.is_default).to be true
  end

  it "does not touch the default of another shop" do
    other = described_class.create!(customer: customer, shop: create(:shop, approved: true), address: "Rua Z", is_default: true)
    build_address(is_default: true).save!

    expect(other.reload.is_default).to be true
  end

  it "finds the same address ignoring case and spaces" do
    saved = build_address.tap(&:save!)

    found = described_class.find_same(customer: customer, shop: shop, address: " rua a ", number: "10", neighborhood: "centro")

    expect(found).to eq(saved)
  end

  it "rejects a neighborhood from another shop" do
    other_config = create(:shop_delivery_config, shop: create(:shop, approved: true))
    neighborhood = other_config.shop_delivery_neighborhoods.create!(name: "Outro", amount: 5)

    expect(build_address(shop_delivery_neighborhood: neighborhood)).not_to be_valid
  end
end
