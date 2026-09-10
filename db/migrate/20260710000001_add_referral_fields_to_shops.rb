class AddReferralFieldsToShops < ActiveRecord::Migration[8.0]
  def up
    add_column :shops, :referral_code, :string
    add_column :shops, :referred_by_shop_id, :bigint
    add_column :shops, :referred_at, :datetime
    add_column :shops, :commissions_blocked, :boolean, default: false, null: false
    add_column :shops, :commissions_blocked_reason, :text
    add_column :shops, :commissions_blocked_at, :datetime

    Shop.find_each do |shop|
      shop.update_column(:referral_code, generate_unique_code)
    end

    change_column_null :shops, :referral_code, false
    add_index :shops, :referral_code, unique: true
    add_index :shops, :referred_by_shop_id
    add_foreign_key :shops, :shops, column: :referred_by_shop_id
  end

  def down
    remove_foreign_key :shops, column: :referred_by_shop_id
    remove_index :shops, :referred_by_shop_id
    remove_index :shops, :referral_code
    remove_column :shops, :commissions_blocked_at
    remove_column :shops, :commissions_blocked_reason
    remove_column :shops, :commissions_blocked
    remove_column :shops, :referred_at
    remove_column :shops, :referred_by_shop_id
    remove_column :shops, :referral_code
  end

  private

  def generate_unique_code
    loop do
      code = SecureRandom.alphanumeric(8).upcase
      break code unless Shop.exists?(referral_code: code)
    end
  end
end
