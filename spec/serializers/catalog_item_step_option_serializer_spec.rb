require "rails_helper"

RSpec.describe CatalogItemStepOptionSerializer do
  let(:step_option) { create(:catalog_item_step_option, name: "Sem cebola", price: 3.5) }
  let(:serializer) { described_class.new(step_option) }
  let(:serialization) { serializer.serializable_hash }

  it "serializes the name attribute" do
    expect(serialization[:data][:attributes]).to include(name: "Sem cebola")
  end

  it "serializes the price attribute" do
    expect(serialization[:data][:attributes]).to include(price: 3.5)
  end

  it "does not include unexpected attributes" do
    expect(serialization[:data][:attributes].keys).to match_array([ :name, :description, :price, :active, :image_url ])
  end
end
