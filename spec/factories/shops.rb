FactoryBot.define do
  factory :shop do
    name { FFaker::Company.name }
    cellphone { FFaker::PhoneNumberBR.phone_number }

    after(:build) do |shop|
      shop.slug = shop.name.parameterize
    end
  end
end
