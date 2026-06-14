class AddDefaultWorkingScheduleToExistingShops < ActiveRecord::Migration[8.0]
  def up
    Shop.find_each do |shop|
      next if shop.shop_working_schedules.any?

      schedule = shop.shop_working_schedules.create!(
        name: "Horário Principal",
        active: true
      )

      (0..6).each do |day|
        schedule.days.create!(day_of_week: day, active: false)
      end
    end
  end

  def down
    # Sem remoção automática para evitar efeitos colaterais indesejados
  end
end
