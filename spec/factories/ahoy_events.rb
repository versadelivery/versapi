FactoryBot.define do
  factory :ahoy_event, class: "Ahoy::Event" do
    association :visit, factory: :ahoy_visit
    name { "catalog_view" }
    properties { {} }
    time { Time.current }
  end
end
