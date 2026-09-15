FactoryBot.define do
  factory :order_address do
    order
    address { "Rua Major Joaquim Alexandre, 100" }
    neighborhood { "Centro" }

    trait :geolocated do
      latitude { -3.6900000 }
      longitude { -39.5900000 }
      store_latitude { -3.6841324 }
      store_longitude { -39.5851265 }
      distance_km { 4.7 }
      duration_minutes { 12 }
      delivery_fee_kind { :per_km }
    end
  end
end
