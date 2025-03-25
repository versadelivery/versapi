FactoryBot.define do
  factory :shop_user do
    name { FFaker::Name.name }
    email { FFaker::Internet.safe_email }
    password { FFaker::Internet.password }
    role { :owner }
    shop { create(:shop) }
  end
end
