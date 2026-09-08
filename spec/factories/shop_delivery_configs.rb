FactoryBot.define do
  factory :shop_delivery_config do
    shop
    delivery_fee_kind { :to_be_agreed }

    trait :fixed do
      delivery_fee_kind { :fixed }
      amount { 5.0 }
    end

    trait :per_neighborhood do
      delivery_fee_kind { :per_neighborhood }
      amount { 5.0 }
    end

    trait :per_km do
      delivery_fee_kind { :per_km }
      latitude { -3.6841324 }
      longitude { -39.5851265 }
      location_address { "Rua Major Joaquim Alexandre, Centro, Itapajé - CE" }

      transient do
        tiers do
          [
            { min_km: 0, max_km: 3, amount: 5 },
            { min_km: 3, max_km: 5, amount: 8 },
            { min_km: 5, max_km: 10, amount: 12 },
            { min_km: 10, max_km: nil, amount: 20 }
          ]
        end
      end

      after(:create) do |config, evaluator|
        evaluator.tiers.each { |tier| config.shop_delivery_distance_tiers.create!(tier) }
      end
    end
  end
end
