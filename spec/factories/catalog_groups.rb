FactoryBot.define do
  factory :catalog_group do
    name { FFaker::Product.product_name }
    description { FFaker::Lorem.paragraph }
    priority { rand(0..10) }
    shop { create(:shop) }
  end
end
