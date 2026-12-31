FactoryBot.define do
  factory :shop_group do
    name { "#{FFaker::Company.name} #{SecureRandom.hex(2)}" }
    slug { "#{name.parameterize.first(45)}-#{SecureRandom.hex(3)}" }
    status { :active }
  end
end
