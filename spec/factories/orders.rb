FactoryBot.define do
  factory :order do
    shop
    status { :received }
    payment_method { :cash }
    total_price { 50.0 }
    total_items_price { 50.0 }
  end
end
