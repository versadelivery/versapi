class AddAsaasPixFieldsToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :asaas_payment_id, :string
    add_column :orders, :asaas_pix_code, :text
    add_column :orders, :asaas_pix_expires_at, :datetime

    add_index :orders, :asaas_payment_id, unique: true, where: "asaas_payment_id IS NOT NULL"
  end
end
