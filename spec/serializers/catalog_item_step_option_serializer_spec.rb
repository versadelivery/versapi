require "rails_helper"

RSpec.describe CatalogItemStepOptionSerializer do
  let(:step_option) { create(:catalog_item_step_option, name: "Sem cebola") }
  let(:serializer) { described_class.new(step_option) }
  let(:serialization) { serializer.serializable_hash }

  it "serializes the name attribute" do
    expect(serialization[:data][:attributes]).to include(name: "Sem cebola")
  end

  it "does not include unexpected attributes" do
    expect(serialization[:data][:attributes].keys).to eq([ :name ])
  end
end
