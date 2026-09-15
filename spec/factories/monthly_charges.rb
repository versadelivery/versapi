FactoryBot.define do
  factory :monthly_charge do
    association :shop

    reference_month { Date.current.month }
    reference_year { Date.current.year }
    monthly_revenue { 5000.0 }
    billing_tier { :tier_79 }
    charge_amount { 79.0 }
    due_date { Date.new(reference_year, reference_month, 1).next_month.change(day: 7) }
    status { :pending }

    trait :paid do
      status { :paid }
      paid_at { 1.day.ago }
    end

    trait :free do
      monthly_revenue { 500.0 }
      billing_tier { :free }
      charge_amount { 0.0 }
      status { :paid }
    end
  end
end
