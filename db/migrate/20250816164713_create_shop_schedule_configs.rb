class CreateShopScheduleConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_schedule_configs do |t|
      t.boolean :sunday_active
      t.datetime :sunday_open
      t.datetime :sunday_close
      t.boolean :monday_active
      t.datetime :monday_open
      t.datetime :monday_close
      t.boolean :tuesday_active
      t.datetime :tuesday_open
      t.datetime :tuesday_close
      t.boolean :wednesday_active
      t.datetime :wednesday_open
      t.datetime :wednesday_close
      t.boolean :thursday_active
      t.datetime :thursday_open
      t.datetime :thursday_close
      t.boolean :friday_active
      t.datetime :friday_open
      t.datetime :friday_close
      t.boolean :saturday_active
      t.datetime :saturday_open
      t.datetime :saturday_close
      t.references :shop, null: false, foreign_key: true

      t.timestamps
    end
  end
end
