FactoryBot.define do
  factory :commission_payout do
    association :shop

    total_amount { 9.48 }
    status { :pending }
    pix_key { FFaker::Internet.email }
    document { "123.456.789-00" }

    trait :paid do
      status { :paid }
      paid_at { 1.day.ago }
      notes { "Repasse realizado via PIX" }
    end
  end
end
