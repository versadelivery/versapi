FactoryBot.define do
  factory :table do
    sequence(:number) { |n| n }
    capacity { 4 }
    active { true }
    shape { :square }
    position_x { 0 }
    position_y { 0 }
    association :shop

    trait :round do
      shape { :round }
    end

    trait :rectangle do
      shape { :rectangle }
    end

    trait :inactive do
      active { false }
    end

    trait :vip do
      label { "Mesa VIP" }
      capacity { 8 }
    end
  end
end
