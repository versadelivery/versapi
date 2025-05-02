class OrderAddress < ApplicationRecord
  belongs_to :order
  belongs_to :neighborhood, optional: true
end
