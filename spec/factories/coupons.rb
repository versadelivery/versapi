FactoryBot.define do
  factory :coupon do
    code { "CUPOM#{SecureRandom.hex(3).upcase}" }
    discount_type { :fixed_value }
    value { 10.0 }
    minimum_order_value { 0 }
    active { true }
    association :shop

    trait :percentage do
      discount_type { :percentage }
      value { 15.0 }
    end

    trait :expired do
      starts_at { 2.days.ago }
      expires_at { 1.day.ago }
    end

    trait :not_started do
      starts_at { 1.day.from_now }
      expires_at { 2.days.from_now }
    end

    trait :exhausted do
      usage_limit { 5 }
      usage_count { 5 }
    end

    trait :inactive do
      active { false }
    end

    trait :unlimited do
      usage_limit { nil }
    end
  end
end
