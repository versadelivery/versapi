class ShopScheduleConfig < ApplicationRecord
  belongs_to :shop

  validate :second_periods_are_valid

  private

  def second_periods_are_valid
    %w[sunday monday tuesday wednesday thursday friday saturday].each do |day|
      opening = public_send("#{day}_second_open")
      closing = public_send("#{day}_second_close")
      first_close = public_send("#{day}_close")

      if opening.present? != closing.present?
        errors.add(:base, "Informe a abertura e o fechamento do segundo período de #{day}")
      elsif opening && closing
        errors.add(:base, "O segundo período de #{day} deve terminar depois de começar") if closing <= opening
        errors.add(:base, "O segundo período de #{day} deve começar após o primeiro") if first_close && opening < first_close
      end
    end
  end
end
