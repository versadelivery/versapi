class AddPixKeyFieldsToShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_payment_configs, :manual_pix_payment_moment, :integer, default: 0, null: false
    add_column :shop_payment_configs, :pix_key, :string
    add_column :shop_payment_configs, :pix_key_otp, :string
    add_column :shop_payment_configs, :pix_key_otp_expires_at, :datetime
  end
end
