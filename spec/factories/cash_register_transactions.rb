FactoryBot.define do
  factory :cash_register_transaction do
    cash_register
    kind { :opening }
    amount { 100.0 }
    description { "Abertura de caixa" }
  end
end
