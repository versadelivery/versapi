FactoryBot.define do
  factory :catalog_items_ingredient do
    association :catalog_item
    association :ingredient
  end
end
