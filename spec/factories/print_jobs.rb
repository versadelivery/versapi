FactoryBot.define do
  factory :print_job do
    association :shop
    order { association(:order, shop: shop) }
    receipt_mode { "summary" }
    font_size { "medium" }
    source { "manual" }
    status { "pending" }
  end
end
