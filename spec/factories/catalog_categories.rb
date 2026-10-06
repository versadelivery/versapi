FactoryBot.define do
  factory :catalog_category do
    name { "Categoria #{SecureRandom.hex(3)}" }
    priority { 0 }
    shop { create(:shop) }
  end
end
