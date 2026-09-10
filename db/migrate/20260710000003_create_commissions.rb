class CreateCommissions < ActiveRecord::Migration[8.0]
  def change
    create_table :commissions do |t|
      t.references :referrer_shop, null: false, foreign_key: { to_table: :shops }, index: true
      t.references :referred_shop, null: false, foreign_key: { to_table: :shops }, index: true
      t.references :monthly_charge, null: false, foreign_key: true, index: { unique: true }
      t.bigint :commission_payout_id
      t.integer :reference_month, null: false
      t.integer :reference_year, null: false
      t.decimal :base_amount, precision: 10, scale: 2, null: false
      t.decimal :rate, precision: 5, scale: 2, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.integer :status, default: 0, null: false
      t.date :available_at

      t.timestamps
    end

    add_index :commissions, :commission_payout_id
    add_index :commissions, [ :referrer_shop_id, :status ]
  end
end
