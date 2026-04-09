FactoryBot.define do
  factory :shop_order_flow_config do
    shop
    statuses { %w[received accepted in_preparation ready left_for_delivery delivered] }
  end
end
