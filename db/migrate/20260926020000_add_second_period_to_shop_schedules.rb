class AddSecondPeriodToShopSchedules < ActiveRecord::Migration[8.0]
  DAYS = %w[sunday monday tuesday wednesday thursday friday saturday].freeze

  def change
    add_column :shop_working_schedule_days, :second_open, :time
    add_column :shop_working_schedule_days, :second_close, :time

    DAYS.each do |day|
      add_column :shop_schedule_configs, "#{day}_second_open", :time
      add_column :shop_schedule_configs, "#{day}_second_close", :time
    end
  end
end
