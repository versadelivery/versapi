class CreateMultilojaTables < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_groups do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.integer :status, default: 0, null: false
      t.boolean :billing_delinquent, default: false, null: false
      t.datetime :delinquent_since
      t.string :referral_code, null: false
      t.references :referred_by_group, foreign_key: { to_table: :shop_groups }, null: true
      t.datetime :referred_at
      t.boolean :commissions_blocked, default: false, null: false
      t.text :commissions_blocked_reason
      t.datetime :commissions_blocked_at

      t.timestamps
    end

    add_index :shop_groups, :slug, unique: true
    add_index :shop_groups, :referral_code, unique: true
    add_index :shop_groups, :billing_delinquent
    add_index :shop_groups, :status

    create_table :group_memberships do |t|
      t.references :user, null: false, foreign_key: true
      t.references :group, null: false, foreign_key: { to_table: :shop_groups }
      t.integer :role, default: 0, null: false

      t.timestamps
    end

    add_index :group_memberships, [ :user_id, :group_id ], unique: true

    create_table :shop_memberships do |t|
      t.references :user, null: false, foreign_key: true
      t.references :shop, null: false, foreign_key: true
      t.integer :role, null: false
      t.jsonb :permissions

      t.timestamps
    end

    add_index :shop_memberships, [ :user_id, :shop_id ], unique: true
  end
end
