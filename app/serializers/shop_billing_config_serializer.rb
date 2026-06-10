class ShopBillingConfigSerializer < ApplicationSerializer
  attributes :id, :billing_email, :billing_active, :created_at, :updated_at

  attribute :document_masked do |object|
    doc = object.document.to_s.gsub(/\D/, "")
    if doc.length == 11
      "#{doc[0..2]}.XXX.XXX-#{doc[-2..]}"
    elsif doc.length == 14
      "#{doc[0..1]}.XXX.XXX/XXXX-#{doc[-2..]}"
    else
      "***"
    end
  end

  attribute :has_asaas_customer do |object|
    object.asaas_customer_id.present?
  end
end
