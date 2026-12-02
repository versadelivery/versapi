class AddCancellationAuditToOrders < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def up
    add_column :orders, :cancelled_at, :datetime
    add_column :orders, :cancelled_by_user_id, :bigint
    # Pedidos já cancelados: a melhor data que existe é a da última atualização
    execute "UPDATE orders SET cancelled_at = updated_at WHERE status = 7 AND cancelled_at IS NULL"
    add_index :orders, [ :shop_id, :cancelled_at ], where: "cancelled_at IS NOT NULL",
              name: "index_orders_on_shop_id_and_cancelled_at", algorithm: :concurrently
  end

  def down
    remove_index :orders, name: "index_orders_on_shop_id_and_cancelled_at", algorithm: :concurrently
    remove_column :orders, :cancelled_by_user_id
    remove_column :orders, :cancelled_at
  end
end
