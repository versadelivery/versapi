FactoryBot.define do
  factory :shop_working_schedule do
    association :shop
    name { "Horário Padrão" }
    active { false }

    trait :active do
      active { true }
    end

    trait :with_days do
      after(:create) do |schedule|
        (0..6).each do |day|
          create(:shop_working_schedule_day, shop_working_schedule: schedule, day_of_week: day)
        end
      end
    end
  end
end
