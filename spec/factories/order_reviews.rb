FactoryBot.define do
  factory :order_review do
    order
    shop { order.shop }
    customer { order.customer }
    rating { rand(1..5) }
    comment { FFaker::Lorem.sentence }
  end
end
