class CreateCatalogItemStepOptions < ActiveRecord::Migration[8.0]
  def change
    create_table :catalog_item_step_options do |t|
      t.string :name, null: false
      t.references :catalog_item_step, foreign_key: true, null: false

      t.timestamps
    end
  end
end
