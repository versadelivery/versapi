class ShopWorkingScheduleSerializer < ApplicationSerializer
  attributes :id, :name, :active

  attribute :days do |object|
    ShopWorkingScheduleDaySerializer.new(object.days.order(:day_of_week)).serializable_hash[:data]
  end
end
