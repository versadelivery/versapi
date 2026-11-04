require "rails_helper"

RSpec.describe CatalogItemSerializer do
  let(:item) { create(:catalog_item, item_type: :weight_per_kg, barcode: "7908412514920", scale_code: 45) }

  def attributes_for(params = {})
    described_class.new(item, params: params).serializable_hash[:data][:attributes]
  end

  it "omits barcode and scale_code without the admin param" do
    expect(attributes_for).not_to include(:barcode, :scale_code)
  end

  it "includes barcode and scale_code with params admin: true" do
    expect(attributes_for(admin: true)).to include(barcode: "7908412514920", scale_code: 45)
  end

  it "keeps barcode and scale_code out of the public group payload" do
    group = item.catalog_group

    public_item = CatalogGroupSerializer.new(group).serializable_hash.dig(:data, :attributes, :items).first
    admin_item = CatalogGroupSerializer.new(group, params: { admin: true }).serializable_hash.dig(:data, :attributes, :items).first

    expect(public_item[:attributes]).not_to include(:barcode, :scale_code)
    expect(admin_item[:attributes]).to include(barcode: "7908412514920", scale_code: 45)
  end

  it "keeps cost and ncm_code out of the public payload" do
    item.update_columns(cost: 12.5, ncm_code: "02011000")

    expect(attributes_for).not_to include(:cost, :ncm_code)
    expect(attributes_for(admin: true)).to include(cost: 12.5, ncm_code: "02011000")

    public_item = CatalogGroupSerializer.new(item.catalog_group).serializable_hash.dig(:data, :attributes, :items).first
    expect(public_item[:attributes]).not_to include(:cost, :ncm_code)
  end
end
