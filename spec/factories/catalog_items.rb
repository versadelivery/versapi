FactoryBot.define do
  factory :catalog_item do
    name { "Item #{SecureRandom.hex(4)}" }
    description { "Descrição do item" }
    item_type { :unit }
    unit_of_measurement { :kg }
    price { 10.0 }
    price_with_discount { 9.0 }
    measure_interval { 0.1 }
    min_weight { 0.1 }
    max_weight { 10.0 }
    priority { 0 }
    association :catalog_group
  end
end
