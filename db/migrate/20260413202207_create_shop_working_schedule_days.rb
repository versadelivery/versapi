class CreateShopWorkingScheduleDays < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_working_schedule_days do |t|
      t.references :shop_working_schedule, null: false, foreign_key: true
      t.integer :day_of_week, null: false
      t.time :open
      t.time :close
      t.boolean :active, null: false, default: false

      t.timestamps
    end

    add_index :shop_working_schedule_days,
              [ :shop_working_schedule_id, :day_of_week ],
              unique: true,
              name: "index_working_schedule_days_unique"
  end
end
