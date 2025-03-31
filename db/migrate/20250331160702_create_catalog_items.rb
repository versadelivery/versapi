class CreateCatalogItems < ActiveRecord::Migration[8.0]
  def change
    create_table :catalog_items do |t|
      t.string :name, null: false
      t.text :description
      t.integer :item_type, null: false
      t.integer :unit_of_measurement, null: false
      t.decimal :price, precision: 10, scale: 2, null: false
      t.decimal :price_with_discount, precision: 10, scale: 2
      t.decimal :measure_interval, precision: 10, scale: 2
      t.decimal :min_weight, precision: 10, scale: 2
      t.decimal :max_weight, precision: 10, scale: 2
      t.integer :priority, default: 0
      t.references :catalog_group, foreign_key: true

      t.timestamps
    end
  end
end
