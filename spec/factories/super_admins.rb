FactoryBot.define do
  factory :super_admin do
    name { FFaker::Name.name }
    email { FFaker::Internet.safe_email }
    password { "password123" }
  end
end
