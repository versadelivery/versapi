class ShopResellerConfigSerializer < ApplicationSerializer
  attributes :id, :pix_key, :pix_key_type, :document, :bank_name, :bank_agency, :bank_account
end
