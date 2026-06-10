class AddManualPixPaymentMomentToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :manual_pix_payment_moment, :integer
  end
end
