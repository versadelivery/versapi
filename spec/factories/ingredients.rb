FactoryBot.define do
  factory :ingredient do
    name { "Ingrediente #{SecureRandom.hex(4)}" }
    in_stock { true }
    association :shop
  end
end
