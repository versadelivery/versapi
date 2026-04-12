FactoryBot.define do
  factory :fiscal_note do
    shop
    order
    status      { :pending }
    provider    { "nfe_io" }
    provider_id { nil }
  end

  trait :processing do
    status      { :processing }
    provider_id { "nfe_abc123" }
  end

  trait :issued do
    status      { :issued }
    provider_id { "nfe_abc123" }
    nfe_number  { "000000001" }
    nfe_series  { "1" }
    access_key  { "35240101234567890001550010000000011000000011" }
    pdf_url     { "https://nfe.api.nfe.io/v2/productinvoices/35240101234567890001550010000000011000000011.pdf" }
    issued_at   { Time.current }
  end

  trait :error do
    status        { :error }
    error_message { "Rejeição: CNPJ do emitente inválido" }
  end
end
