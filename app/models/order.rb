class Order < ApplicationRecord
  belongs_to :customer

  enum :status, {
    received: 0,
    accepted: 1,
    in_analysis: 2,
    in_prepare: 3,
    ready: 4
  }
end
