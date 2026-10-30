require "rails_helper"

RSpec.describe ReducedShopSerializer do
  let(:shop) { create(:shop) }

  def attributes_for(record)
    described_class.new(record).serializable_hash[:data][:attributes]
  end

  it "exposes the barcode reader settings with their defaults" do
    expect(attributes_for(shop)).to include(barcode_not_found_action: "notice", scale_label_mode: "weight")
  end

  it "exposes the values the shop chose" do
    shop.update!(barcode_not_found_action: :quick_create, scale_label_mode: :total)

    expect(attributes_for(shop)).to include(barcode_not_found_action: "quick_create", scale_label_mode: "total")
  end
end
