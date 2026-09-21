FactoryBot.define do
  factory :commission do
    association :referrer_shop, factory: :shop
    association :referred_shop, factory: :shop
    association :monthly_charge

    reference_month { Date.current.month }
    reference_year { Date.current.year }
    base_amount { 59.00 }
    rate { 12.0 }
    amount { (base_amount * rate / 100).round(2) }
    status { :pending }
    available_at { 21.days.from_now.to_date }

    trait :available do
      status { :available }
      available_at { 1.day.ago.to_date }
    end

    trait :paid do
      status { :paid }
      available_at { 20.days.ago.to_date }
      association :commission_payout
    end

    trait :reversed do
      status { :reversed }
    end

    trait :suspended do
      status { :suspended }
    end
  end
end
