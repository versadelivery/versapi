FactoryBot.define do
  factory :customer do
    name { FFaker::Name.name }
    email { FFaker::Internet.safe_email }
    cellphone { FFaker::PhoneNumberBR.phone_number }
    password { "password123" }
  end
end
