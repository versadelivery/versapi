class CreateCatalogItemSteps < ActiveRecord::Migration[7.1]
  def change
    create_table :catalog_item_steps do |t|
      t.string :name, null: false
      t.references :catalog_item, foreign_key: true, null: false

      t.timestamps
    end
  end
end
