require "rails_helper"

RSpec.describe ShopBillingConfigSerializer do
  let(:shop) { create(:shop) }
  let(:billing_config) do
    ShopBillingConfig.create!(
      shop: shop,
      document: "12.345.678/0001-95",
      billing_email: "billing@shop.com",
      billing_active: true,
      asaas_customer_id: nil
    )
  end
  let(:serializer) { described_class.new(billing_config) }
  let(:serialization) { serializer.serializable_hash }
  let(:attrs) { serialization[:data][:attributes] }

  it "serializes billing_email" do
    expect(attrs[:billing_email]).to eq("billing@shop.com")
  end

  it "serializes billing_active" do
    expect(attrs[:billing_active]).to be true
  end

  it "serializes id, created_at, updated_at" do
    expect(attrs).to have_key(:id)
    expect(attrs).to have_key(:created_at)
    expect(attrs).to have_key(:updated_at)
  end

  it "masks the document" do
    expect(attrs[:document_masked]).to match(/XXX/)
  end

  context "when document is a CPF" do
    let(:billing_config) do
      ShopBillingConfig.create!(
        shop: shop,
        document: "529.982.247-25",
        billing_email: "billing@shop.com",
        billing_active: true
      )
    end

    it "masks the CPF document" do
      expect(attrs[:document_masked]).to eq("529.XXX.XXX-25")
    end
  end

  it "does not expose raw document" do
    expect(attrs.keys).not_to include(:document)
  end

  context "has_asaas_customer" do
    it "returns false when no asaas_customer_id" do
      expect(attrs[:has_asaas_customer]).to be false
    end

    context "when asaas_customer_id is present" do
      let(:billing_config) do
        ShopBillingConfig.create!(
          shop: shop,
          document: "12.345.678/0001-95",
          billing_email: "billing@shop.com",
          asaas_customer_id: "cus_abc"
        )
      end

      it "returns true" do
        expect(attrs[:has_asaas_customer]).to be true
      end
    end
  end
end
