class ChangeScheduleFieldsToTime < ActiveRecord::Migration[8.0]
  def up
    # Alterar todos os campos de horário de datetime para time
    change_column :shop_schedule_configs, :sunday_open, :time
    change_column :shop_schedule_configs, :sunday_close, :time
    change_column :shop_schedule_configs, :monday_open, :time
    change_column :shop_schedule_configs, :monday_close, :time
    change_column :shop_schedule_configs, :tuesday_open, :time
    change_column :shop_schedule_configs, :tuesday_close, :time
    change_column :shop_schedule_configs, :wednesday_open, :time
    change_column :shop_schedule_configs, :wednesday_close, :time
    change_column :shop_schedule_configs, :thursday_open, :time
    change_column :shop_schedule_configs, :thursday_close, :time
    change_column :shop_schedule_configs, :friday_open, :time
    change_column :shop_schedule_configs, :friday_close, :time
    change_column :shop_schedule_configs, :saturday_open, :time
    change_column :shop_schedule_configs, :saturday_close, :time
  end

  def down
    # Reverter para datetime se necessário
    change_column :shop_schedule_configs, :sunday_open, :datetime
    change_column :shop_schedule_configs, :sunday_close, :datetime
    change_column :shop_schedule_configs, :monday_open, :datetime
    change_column :shop_schedule_configs, :monday_close, :datetime
    change_column :shop_schedule_configs, :tuesday_open, :datetime
    change_column :shop_schedule_configs, :tuesday_close, :datetime
    change_column :shop_schedule_configs, :wednesday_open, :datetime
    change_column :shop_schedule_configs, :wednesday_close, :datetime
    change_column :shop_schedule_configs, :thursday_open, :datetime
    change_column :shop_schedule_configs, :thursday_close, :datetime
    change_column :shop_schedule_configs, :friday_open, :datetime
    change_column :shop_schedule_configs, :friday_close, :datetime
    change_column :shop_schedule_configs, :saturday_open, :datetime
    change_column :shop_schedule_configs, :saturday_close, :datetime
  end
end
