class ShopPaymentConfigSerializer < ApplicationSerializer
  attributes :cash, :debit, :credit, :manual_pix
end
