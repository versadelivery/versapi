class OrderItemStep < ApplicationRecord
  belongs_to :order_item
  belongs_to :catalog_item_step, optional: true
  belongs_to :catalog_item_step_option, optional: true
end
