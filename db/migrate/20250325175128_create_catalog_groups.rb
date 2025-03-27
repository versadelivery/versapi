class CreateCatalogGroups < ActiveRecord::Migration[8.0]
  def change
    create_table :catalog_groups do |t|
      t.string :name, null: false
      t.text :description
      t.integer :priority, default: 0
      t.references :shop, null: false, foreign_key: true

      t.timestamps
    end
  end
end
