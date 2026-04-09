FactoryBot.define do
  factory :table_session do
    association :table
    shop { table.shop }
    association :opened_by, factory: :user
    opened_at { Time.current }
    status { :open }
    customer_count { 1 }
    total_amount { 0 }

    trait :closed do
      status { :closed }
      closed_at { Time.current }
      association :closed_by, factory: :user
      total_amount { 150.0 }
    end

    trait :with_customer do
      customer_name { FFaker::Name.name }
      customer_count { 3 }
    end
  end
end
