class ShopWorkingScheduleDay < ApplicationRecord
  belongs_to :shop_working_schedule

  validates :day_of_week, presence: true,
                          inclusion: { in: 0..6 },
                          uniqueness: { scope: :shop_working_schedule_id }
  validate :second_period_is_complete
  validate :periods_do_not_overlap

  private

  def second_period_is_complete
    return if second_open.present? == second_close.present?

    errors.add(:base, "Informe a abertura e o fechamento do segundo período")
  end

  def periods_do_not_overlap
    return unless open && close && second_open && second_close
    return if close.seconds_since_midnight <= second_open.seconds_since_midnight

    errors.add(:second_open, "deve ser depois do fechamento do primeiro período")
  end
end
