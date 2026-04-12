require "rails_helper"

RSpec.describe ShopFiscalConfig, type: :model do
  let(:shop) { create(:shop) }
  subject { build(:shop_fiscal_config, shop: shop) }

  describe "associations" do
    it { should belong_to(:shop) }
  end

  describe "validations" do
    it { should validate_uniqueness_of(:shop_id) }
  end

  describe "enums" do
    it { should define_enum_for(:provider).with_values(nfe_io: 0) }
    it { should define_enum_for(:tax_regime).with_values(simples_nacional: 0, lucro_presumido: 1, lucro_real: 2) }
    it { should define_enum_for(:environment).with_values(sandbox: 0, production: 1) }
  end

  describe "defaults" do
    it "defaults enabled to false" do
      config = ShopFiscalConfig.new
      expect(config.enabled).to be false
    end

    it "defaults ncm_default to 21069090" do
      config = ShopFiscalConfig.new
      expect(config.ncm_default).to eq("21069090")
    end

    it "defaults to simples_nacional" do
      config = ShopFiscalConfig.new
      expect(config.simples_nacional?).to be true
    end
  end
end
