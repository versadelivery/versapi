FactoryBot.define do
  factory :shop_fiscal_config do
    shop
    provider    { :nfe_io }
    api_token   { "test_api_token" }
    company_id  { "test_company_id" }
    ncm_default { "21069090" }
    tax_regime  { :simples_nacional }
    environment { :sandbox }
    enabled     { true }
  end
end
