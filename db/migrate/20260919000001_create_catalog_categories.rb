class CreateCatalogCategories < ActiveRecord::Migration[8.0]
  def change
    create_table :catalog_categories do |t|
      t.references :shop, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description
      t.integer :priority, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    add_index :catalog_categories, [ :shop_id, :name ], unique: true
    add_reference :catalog_groups, :catalog_category, foreign_key: true, null: true
    add_index :catalog_groups, [ :catalog_category_id, :priority ]
  end
end
