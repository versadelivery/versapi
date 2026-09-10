class CreateShopWorkingSchedules < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_working_schedules do |t|
      t.string :name, null: false
      t.boolean :active, null: false, default: false
      t.references :shop, null: false, foreign_key: true

      t.timestamps
    end
  end
end
