class ShopFiscalConfigSerializer < ApplicationSerializer
  attributes :id, :provider, :company_id, :ncm_default,
             :tax_regime, :environment, :enabled, :state_tax_number, :municipal_tax_number, :created_at, :updated_at,
             :buyer_address_city_ibge_code, :buyer_address_city_name, :buyer_address_state, :buyer_address_postal_code

  # CPF padrão do comprador não é exposto no GET (PII); só aceito no PUT.
  attribute(:buyer_consumidor_cpf_set) { |obj| obj.buyer_consumidor_cpf.present? }

  # api_token and webhook_hmac are intentionally excluded from serialization for security
  attribute(:webhook_hmac_set) { |obj| obj.webhook_hmac.present? }
end
