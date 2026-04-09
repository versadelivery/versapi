FactoryBot.define do
  factory :cash_register do
    shop

    trait :closed do
      closed_at { Time.current }
    end
  end
end
