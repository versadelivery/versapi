class CreateTableSessions < ActiveRecord::Migration[8.0]
  def change
    create_table :table_sessions do |t|
      t.references :table, null: false, foreign_key: true
      t.references :shop, null: false, foreign_key: true
      t.references :opened_by, null: false, foreign_key: { to_table: :users }
      t.references :closed_by, foreign_key: { to_table: :users }
      t.datetime :opened_at, null: false
      t.datetime :closed_at
      t.integer :status, default: 0, null: false
      t.string :customer_name
      t.integer :customer_count, default: 1
      t.text :notes
      t.decimal :total_amount, precision: 10, scale: 2, default: 0

      t.timestamps
    end

    add_index :table_sessions, [ :table_id, :status ]
    add_index :table_sessions, [ :shop_id, :status ]
  end
end
