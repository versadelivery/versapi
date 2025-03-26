require "rails_helper"

RSpec.describe ShopSerializer do
  let(:shop) { create(:shop, name: "Test Shop", cellphone: "(11) 99999-9999") }
  let(:serializer) { described_class.new(shop) }
  let(:serialization) { serializer.serializable_hash }

  it "serializes the expected attributes" do
    expect(serialization[:data][:attributes]).to include(
      name: "Test Shop",
      cellphone: "(11) 99999-9999"
    )
  end
end
