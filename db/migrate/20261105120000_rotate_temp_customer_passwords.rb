# Clientes criados pelo pedido (telefone@temp.com) tinham a senha fixa "temp123456",
# o que permitia logar na conta de qualquer um. Troca por um hash de senha aleatória
# que ninguém conhece. Esses clientes só são usados por telefone, não fazem login por senha.
class RotateTempCustomerPasswords < ActiveRecord::Migration[8.0]
  def up
    digest = BCrypt::Password.create(SecureRandom.hex(32))
    count = execute(<<~SQL.squish).cmd_tuples
      UPDATE customers
      SET password_digest = #{connection.quote(digest.to_s)}
      WHERE email LIKE '%@temp.com'
    SQL
    say "#{count} clientes @temp.com com senha rotacionada"
  end

  def down
    # irreversível de propósito: a senha antiga era a falha de segurança
  end
end
