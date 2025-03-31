FactoryBot.define do
  factory :catalog_item_step_option do
    name { "Opção #{SecureRandom.hex(4)}" }
    association :catalog_item_step
  end
end
