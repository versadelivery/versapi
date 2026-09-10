FactoryBot.define do
  factory :shop_delivery_distance_tier do
    shop_delivery_config
    min_km { 0 }
    max_km { 3 }
    amount { 5.0 }
  end
end
