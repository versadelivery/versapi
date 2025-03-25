class CreateShopUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_users do |t|
      t.string :name
      t.string :email
      t.string :password_digest
      t.integer :role
      t.references :shop, null: false, foreign_key: true

      t.timestamps
    end
  end
end
