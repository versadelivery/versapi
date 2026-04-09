class CreateTables < ActiveRecord::Migration[8.0]
  def change
    create_table :tables do |t|
      t.references :shop, null: false, foreign_key: true
      t.integer :number, null: false
      t.string :label
      t.integer :capacity, default: 4
      t.float :position_x, default: 0
      t.float :position_y, default: 0
      t.boolean :active, default: true, null: false
      t.integer :shape, default: 0, null: false

      t.timestamps
    end

    add_index :tables, [ :shop_id, :number ], unique: true
  end
end
