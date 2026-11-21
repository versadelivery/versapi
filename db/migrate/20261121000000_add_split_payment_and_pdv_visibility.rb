class AddSplitPaymentAndPdvVisibility < ActiveRecord::Migration[8.0]
  # Os campos antigos (cash, debit...) passam a significar "aparece no site". Os novos *_pdv controlam o PDV.
  # Cada *_pdv nasce igual ao campo do site, então nada muda para quem já usa.
  PDV_METHODS = { cash: true, debit: true, credit: true, manual_pix: false, store_credit: false, food_voucher: false }.freeze

  def up
    add_column :shop_payment_configs, :allow_split_payment, :boolean, default: false, null: false
    PDV_METHODS.each do |method, default|
      add_column :shop_payment_configs, :"#{method}_pdv", :boolean, default: default, null: false
      execute "UPDATE shop_payment_configs SET #{method}_pdv = COALESCE(#{method}, #{default})"
    end

    create_table :order_payments do |t|
      t.references :order, null: false, foreign_key: true
      t.integer :payment_method, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.bigint :cash_register_transaction_id
      t.timestamps
    end
    add_index :order_payments, :cash_register_transaction_id
  end

  def down
    drop_table :order_payments
    PDV_METHODS.each_key { |method| remove_column :shop_payment_configs, :"#{method}_pdv" }
    remove_column :shop_payment_configs, :allow_split_payment
  end
end
