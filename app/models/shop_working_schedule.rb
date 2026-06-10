class ShopWorkingSchedule < ApplicationRecord
  belongs_to :shop
  has_many :days, class_name: "ShopWorkingScheduleDay", dependent: :destroy

  validates :name, presence: true

  accepts_nested_attributes_for :days, allow_destroy: true
end
