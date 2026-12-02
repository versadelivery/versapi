# Busca de clientes do PDV e carteira de clientes da loja: "pedidos desta loja do cliente X" e "clientes com pedido nesta loja".
class AddShopCustomerIndexToOrders < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def change
    add_index :orders, [ :shop_id, :customer_id ], name: "index_orders_on_shop_id_and_customer_id", algorithm: :concurrently, if_not_exists: true
  end
end
