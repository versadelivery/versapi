class OrderAddress < ApplicationRecord
  belongs_to :order
  belongs_to :neighborhood
end
