require "rails_helper"

RSpec.describe ShopBillingConfig, type: :model do
  let(:shop) { create(:shop) }

  it "accepts a valid CPF as billing document" do
    config = described_class.new(
      shop: shop,
      document: "529.982.247-25",
      billing_email: "billing@example.com"
    )

    expect(config).to be_valid
  end

  it "accepts a valid CNPJ as billing document" do
    config = described_class.new(
      shop: shop,
      document: "11.222.333/0001-81",
      billing_email: "billing@example.com"
    )

    expect(config).to be_valid
  end

  it "rejects invalid CPF/CNPJ documents" do
    config = described_class.new(
      shop: shop,
      document: "111.111.111-11",
      billing_email: "billing@example.com"
    )

    expect(config).not_to be_valid
    expect(config.errors[:document]).to include("deve ser um CPF ou CNPJ válido")
  end
end
