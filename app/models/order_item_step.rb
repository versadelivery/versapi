class OrderItemStep < ApplicationRecord
  belongs_to :order_item
  belongs_to :catalog_item_step
  belongs_to :catalog_item_step_option
end
