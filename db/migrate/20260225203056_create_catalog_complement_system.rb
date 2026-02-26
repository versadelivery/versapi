class CreateCatalogComplementSystem < ActiveRecord::Migration[8.0]
  def change
    create_table :catalog_complement_groups do |t|
      t.string :name, null: false
      t.references :shop, null: false, foreign_key: true
      t.timestamps
    end

    create_table :catalog_complement_options do |t|
      t.string :name, null: false
      t.decimal :price, precision: 10, scale: 2, default: 0
      t.references :catalog_complement_group, null: false, foreign_key: true
      t.timestamps
    end

    create_table :catalog_items_complement_groups do |t|
      t.references :catalog_item, null: false, foreign_key: true
      t.references :catalog_complement_group, null: false, foreign_key: true
      t.timestamps
    end
  end
end
