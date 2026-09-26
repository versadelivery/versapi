class AddUniqueNormalizedEmailToUsers < ActiveRecord::Migration[8.0]
  def change
    add_index :users, "LOWER(BTRIM(email))", unique: true, name: "index_users_on_normalized_email"
  end
end
