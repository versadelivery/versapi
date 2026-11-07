# O cadastro feito no site guardava o celular com máscara ("85 99200-4377") e o PDV, só com dígitos: a mesma
# pessoa virava dois cadastros e o PDV não enxergava o que o site tinha. Aqui tudo passa a ser só dígitos e os
# cadastros repetidos são unidos num só (pedidos, avaliações e endereços vão para o que sobra).
class NormalizeCustomerCellphones < ActiveRecord::Migration[8.0]
  TEMP_SUFFIX = "@temp.com".freeze

  class MigrationCustomer < ApplicationRecord
    self.table_name = "customers"
  end

  def up
    MigrationCustomer.reset_column_information

    MigrationCustomer.find_each.group_by { |customer| customer.cellphone.to_s.gsub(/\D/, "") }.each do |digits, customers|
      next if digits.blank?

      # fica a conta com e-mail de verdade (não o temporário) e, entre iguais, a mais antiga
      keeper = customers.min_by { |c| [ c.email.to_s.end_with?(TEMP_SUFFIX) ? 1 : 0, c.created_at, c.id ] }

      (customers - [ keeper ]).each { |duplicate| merge_into(keeper, duplicate) }

      keeper.update_columns(cellphone: digits) if keeper.cellphone != digits
    end
  end

  def down
    # irreversível: a máscara original não é guardada
  end

  private

  def merge_into(keeper, duplicate)
    execute "UPDATE orders SET customer_id = #{keeper.id} WHERE customer_id = #{duplicate.id}"
    execute "UPDATE order_reviews SET customer_id = #{keeper.id} WHERE customer_id = #{duplicate.id}"
    # só um endereço padrão por cliente e loja: os do cadastro repetido entram como não padrão
    execute "UPDATE customer_addresses SET customer_id = #{keeper.id}, is_default = FALSE WHERE customer_id = #{duplicate.id}"

    updates = {}
    updates[:name] = duplicate.name if keeper.name.blank? && duplicate.name.present?
    updates[:blocked] = true if duplicate.blocked && !keeper.blocked
    updates[:created_by_shop_id] = duplicate.created_by_shop_id if keeper.created_by_shop_id.nil? && duplicate.created_by_shop_id
    keeper.update_columns(updates) if updates.any?

    duplicate.delete
  end
end
