class CreateCommissionPayouts < ActiveRecord::Migration[8.0]
  def change
    create_table :commission_payouts do |t|
      t.references :shop, null: false, foreign_key: true, index: true
      t.decimal :total_amount, precision: 10, scale: 2, null: false
      t.integer :status, default: 0, null: false
      t.datetime :paid_at
      t.text :notes
      t.string :receipt_url
      t.string :pix_key
      t.string :document

      t.timestamps
    end

    add_index :commission_payouts, :status
  end
end
