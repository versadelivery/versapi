FactoryBot.define do
  factory :catalog_item_step do
    name { "Passo #{SecureRandom.hex(4)}" }
    association :catalog_item
  end
end
