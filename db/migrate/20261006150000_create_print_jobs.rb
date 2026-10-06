class CreatePrintJobs < ActiveRecord::Migration[8.0]
  def change
    create_table :print_jobs do |t|
      t.references :shop, null: false, foreign_key: true
      t.references :order, null: false, foreign_key: true
      t.string :receipt_mode, null: false
      t.string :font_size, null: false, default: "medium"
      t.string :source, null: false, default: "manual"
      t.string :status, null: false, default: "pending"
      t.integer :attempts, null: false, default: 0
      t.text :error_message
      t.datetime :claimed_at
      t.datetime :printed_at
      t.timestamps
    end

    add_index :print_jobs, [ :shop_id, :status, :created_at ]
    add_index :print_jobs, [ :order_id, :receipt_mode ], unique: true,
              where: "source = 'automatic'", name: "index_unique_automatic_print_jobs"
  end
end
