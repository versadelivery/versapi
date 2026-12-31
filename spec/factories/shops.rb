FactoryBot.define do
  factory :shop do
    name { FFaker::Company.name }
    cellphone { FFaker::PhoneNumberBR.phone_number }
    status { approved ? :published : :draft }

    after(:build) do |shop|
      shop.slug = shop.name.parameterize if shop.slug.blank?
    end
  end
end
