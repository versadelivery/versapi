class AddReviewTokenToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :review_token, :string
    add_index :orders, :review_token, unique: true
  end
end
