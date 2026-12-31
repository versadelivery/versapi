FactoryBot.define do
  factory :customer do
    name { FFaker::Name.name }
    email { FFaker::Internet.safe_email }
    cellphone { FFaker::PhoneNumberBR.phone_number }
    password { "password123" }
    group { created_by_shop&.group || ShopGroup.order(:id).first || create(:shop_group) }
  end
end
