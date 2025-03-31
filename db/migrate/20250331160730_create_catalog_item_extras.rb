class CreateCatalogItemExtras < ActiveRecord::Migration[8.0]
  def change
    create_table :catalog_item_extras do |t|
      t.string :name, null: false
      t.decimal :price, precision: 10, scale: 2, null: false
      t.references :catalog_item, foreign_key: true, null: false

      t.timestamps
    end
  end
end
