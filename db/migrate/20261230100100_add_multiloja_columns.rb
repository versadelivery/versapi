class AddMultilojaColumns < ActiveRecord::Migration[8.0]
  def change
    # Shops: group link, lifecycle status, ordering
    add_reference :shops, :group, foreign_key: { to_table: :shop_groups }, null: true
    add_column :shops, :status, :integer, default: 0, null: false
    add_column :shops, :display_order, :integer, default: 0, null: false
    change_column_null :shops, :referral_code, true

    # Catalog items: explicit shop_id for direct tenant isolation
    add_reference :catalog_items, :shop, foreign_key: true, null: true

    # Orders: explicit group_id for consolidated reporting/billing/customer history
    add_reference :orders, :group, foreign_key: { to_table: :shop_groups }, null: true

    # Customers & addresses: scoped to ShopGroup
    add_reference :customers, :group, foreign_key: { to_table: :shop_groups }, null: true
    add_reference :customer_addresses, :group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :customer_addresses, :shop_id, true

    # Users: scoped to ShopGroup; shop_id remains as legacy/default shop reference
    add_reference :users, :group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :users, :shop_id, true

    # Billing & referral tables: migrated to ShopGroup (shop_id kept nullable during transition)
    add_reference :shop_billing_configs, :group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :shop_billing_configs, :shop_id, true

    add_reference :monthly_charges, :group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :monthly_charges, :shop_id, true

    add_reference :commissions, :referrer_group, foreign_key: { to_table: :shop_groups }, null: true
    add_reference :commissions, :referred_group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :commissions, :referrer_shop_id, true
    change_column_null :commissions, :referred_shop_id, true

    add_reference :commission_payouts, :group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :commission_payouts, :shop_id, true

    add_reference :shop_reseller_configs, :group, foreign_key: { to_table: :shop_groups }, null: true
    change_column_null :shop_reseller_configs, :shop_id, true

    # Drop legacy global unique indexes before backfill (re-added on rollback)
    remove_index :shops, name: "index_shops_on_slug", column: :slug, unique: true
    remove_index :customers, name: "index_customers_on_email", column: :email, unique: true
    remove_index :customer_addresses, name: "index_customer_addresses_one_default", column: [ :customer_id, :shop_id ], unique: true, where: "is_default"
    remove_index :monthly_charges, name: "idx_charges_shop_period", column: [ :shop_id, :reference_year, :reference_month ], unique: true
    remove_index :shop_delivery_configs, name: "index_shop_delivery_configs_on_shop_id", column: :shop_id
  end
end
