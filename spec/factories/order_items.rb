FactoryBot.define do
  factory :order_item do
    order
    catalog_item
    name { FFaker::Product.product_name }
    quantity { rand(1..5) }
    price { 10.0 }
    total_price { price * quantity }
    item_type { :unit }
  end
end
