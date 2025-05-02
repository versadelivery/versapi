class Order < ApplicationRecord
  belongs_to :customer
  belongs_to :shop
  has_one :order_address, dependent: :destroy
  has_many :order_items, dependent: :destroy

  enum :status, {
    received: 0,
    accepted: 1,
    in_analysis: 2,
    in_prepare: 3,
    ready: 4
  }

  enum :payment_method, {
    cash: 0,
    debit: 1,
    credit: 2,
    manual_pix: 3
  }
end
