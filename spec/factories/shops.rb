FactoryBot.define do
  factory :shop do
    name { FFaker::Company.name }
    cellphone { FFaker::PhoneNumberBR.phone_number }
  end
end
