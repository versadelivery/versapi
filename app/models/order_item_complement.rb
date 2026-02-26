class OrderItemComplement < ApplicationRecord
  belongs_to :order_item
  belongs_to :catalog_complement_option
end
