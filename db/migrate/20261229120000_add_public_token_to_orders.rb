# Código secreto do link público do pedido. Aditiva: o default é do banco, então instâncias antigas
# (deploy em andamento) também gravam o código. Preenche os pedidos antigos em lotes, sem transação longa.
class AddPublicTokenToOrders < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  TOKEN_SQL = "replace(gen_random_uuid()::text, '-', '')".freeze
  BATCH = 5_000

  def up
    add_column :orders, :public_token, :string, if_not_exists: true
    # Definido depois do add_column para o Postgres não reescrever a tabela inteira
    change_column_default :orders, :public_token, -> { TOKEN_SQL }

    last_id = select_value("SELECT MAX(id) FROM orders").to_i
    (0..last_id).step(BATCH) do |from|
      execute "UPDATE orders SET public_token = #{TOKEN_SQL} WHERE id > #{from} AND id <= #{from + BATCH} AND public_token IS NULL"
    end
  end

  def down
    remove_column :orders, :public_token, if_exists: true
  end
end
