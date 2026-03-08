class CreateIngredients < ActiveRecord::Migration[8.0]
  def change
    create_table :ingredients do |t|
      t.references :shop, null: false, foreign_key: true
      t.string :name, null: false
      t.boolean :in_stock, default: true, null: false
      t.timestamps
    end

    add_index :ingredients, [ :shop_id, :name ], unique: true

    create_table :catalog_items_ingredients do |t|
      t.references :catalog_item, null: false, foreign_key: true
      t.references :ingredient, null: false, foreign_key: true
      t.timestamps
    end

    add_index :catalog_items_ingredients, [ :catalog_item_id, :ingredient_id ], unique: true, name: "idx_catalog_items_ingredients_unique"
  end
end
