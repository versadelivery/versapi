FactoryBot.define do
  factory :catalog_item_prepare_method do
    name { "Método de Preparo #{SecureRandom.hex(4)}" }
    association :catalog_item
  end
end
