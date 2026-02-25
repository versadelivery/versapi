class CreateMonthlyCharges < ActiveRecord::Migration[8.0]
  def change
    create_table :monthly_charges do |t|
      t.references :shop, null: false, foreign_key: true
      t.integer :reference_month, null: false
      t.integer :reference_year, null: false
      t.decimal :monthly_revenue, precision: 10, scale: 2, null: false
      t.decimal :charge_amount, precision: 10, scale: 2, null: false
      t.integer :billing_tier, null: false
      t.integer :status, default: 0, null: false
      t.date :due_date, null: false
      t.datetime :paid_at
      t.string :asaas_payment_id
      t.string :asaas_invoice_url
      t.text :asaas_pix_code
      t.string :asaas_boleto_url
      t.text :cancellation_reason
      t.datetime :cancelled_at

      t.timestamps
    end

    add_index :monthly_charges, [ :shop_id, :reference_year, :reference_month ],
              unique: true, name: "idx_charges_shop_period"
    add_index :monthly_charges, :status
    add_index :monthly_charges, :due_date
  end
end
