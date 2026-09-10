FactoryBot.define do
  factory :shop_reseller_config do
    association :shop

    pix_key { FFaker::Internet.email }
    pix_key_type { "email" }
    document { "123.456.789-00" }
    bank_name { "Nubank" }
    bank_agency { "0001" }
    bank_account { "12345-6" }
  end
end
