class ShopBillingConfig < ApplicationRecord
  belongs_to :group, class_name: "ShopGroup", inverse_of: :shop_billing_config
  belongs_to :shop, optional: true

  before_validation :sync_group_and_shop

  validates :document, presence: true
  validates :billing_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :group_id, uniqueness: true

  validate :valid_document_format

  private

  def sync_group_and_shop
    self.group ||= shop&.group
    self.shop ||= group&.primary_shop
  end

  def valid_document_format
    return if document.blank?

    unless CPF.valid?(document) || CNPJ.valid?(document)
      errors.add(:document, "deve ser um CPF ou CNPJ válido")
    end
  end
end
