FactoryBot.define do
  factory :shop_working_schedule_day do
    association :shop_working_schedule
    day_of_week { 1 }
    active { false }
    open { "08:00" }
    close { "22:00" }
  end
end
