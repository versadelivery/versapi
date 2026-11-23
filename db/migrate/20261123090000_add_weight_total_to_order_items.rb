class AddWeightTotalToOrderItems < ActiveRecord::Migration[8.0]
  # weight_total: o peso da linha já é o peso de TODAS as unidades (lido da etiqueta/balança). Sem a marca,
  # o peso é por unidade (pedido do cliente) e o valor multiplica pela quantidade.
  def up
    add_column :order_items, :weight_total, :boolean, default: false, null: false
    execute "UPDATE order_items SET weight_total = TRUE WHERE weight_confirmed = TRUE"
  end

  def down
    remove_column :order_items, :weight_total
  end
end
