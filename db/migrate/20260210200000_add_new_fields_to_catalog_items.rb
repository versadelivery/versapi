class AddNewFieldsToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    # Dados Fiscais e Custos
    add_column :catalog_items, :cost, :decimal, precision: 10, scale: 2
    add_column :catalog_items, :ncm_code, :string

    # Regras de Exibição - Destaque
    add_column :catalog_items, :highlight, :boolean, default: false, null: false

    # Regras de Exibição - Dias Ativos
    add_column :catalog_items, :sunday_active, :boolean, default: true, null: false
    add_column :catalog_items, :monday_active, :boolean, default: true, null: false
    add_column :catalog_items, :tuesday_active, :boolean, default: true, null: false
    add_column :catalog_items, :wednesday_active, :boolean, default: true, null: false
    add_column :catalog_items, :thursday_active, :boolean, default: true, null: false
    add_column :catalog_items, :friday_active, :boolean, default: true, null: false
    add_column :catalog_items, :saturday_active, :boolean, default: true, null: false

    # Tags Visuais
    add_column :catalog_items, :promotion_tag, :boolean, default: false, null: false
    add_column :catalog_items, :best_seller_tag, :boolean, default: false, null: false
    add_column :catalog_items, :new_tag, :boolean, default: false, null: false

    # Canais de Venda
    add_column :catalog_items, :available_delivery, :boolean, default: true, null: false
    add_column :catalog_items, :available_dine_in, :boolean, default: true, null: false

    # Índices para otimização de queries
    add_index :catalog_items, :highlight
    add_index :catalog_items, :promotion_tag
    add_index :catalog_items, :best_seller_tag
    add_index :catalog_items, :new_tag
    add_index :catalog_items, :available_delivery
    add_index :catalog_items, :available_dine_in
  end
end
