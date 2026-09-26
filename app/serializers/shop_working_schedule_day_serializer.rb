class ShopWorkingScheduleDaySerializer < ApplicationSerializer
  attributes :id, :day_of_week, :active

  attribute :open do |object|
    object.open&.strftime("%H:%M")
  end

  attribute :close do |object|
    object.close&.strftime("%H:%M")
  end

  attribute :second_open do |object|
    object.second_open&.strftime("%H:%M")
  end

  attribute :second_close do |object|
    object.second_close&.strftime("%H:%M")
  end
end
