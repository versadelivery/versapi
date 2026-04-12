class ShopFiscalConfigSerializer < ApplicationSerializer
  attributes :id, :provider, :company_id, :ncm_default,
             :tax_regime, :environment, :enabled, :created_at, :updated_at

  # api_token is intentionally excluded from serialization for security
end
