class ShopWorkingScheduleDay < ApplicationRecord
  belongs_to :shop_working_schedule

  validates :day_of_week, presence: true,
                          inclusion: { in: 0..6 },
                          uniqueness: { scope: :shop_working_schedule_id }
end
