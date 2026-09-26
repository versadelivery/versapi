class OrderItemPrepareMethod < ApplicationRecord
  belongs_to :order_item
  belongs_to :catalog_item_prepare_method, optional: true
end
