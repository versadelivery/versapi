class AddAdjustmentAmountToOrderPayments < ActiveRecord::Migration[8.0]
  def up
    add_column :order_payments, :adjustment_amount, :decimal, precision: 10, scale: 2, default: 0, null: false
    # Relatórios agora contam pedido entregue mesmo sem pagamento, pela data da entrega
    execute("UPDATE orders SET delivered_at = COALESCE(left_for_delivery_at, updated_at) WHERE status = 6 AND delivered_at IS NULL")
  end

  def down
    remove_column :order_payments, :adjustment_amount
  end
end
