class ShopBillingConfig < ApplicationRecord
  belongs_to :shop

  validates :document, presence: true
  validates :billing_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :shop_id, uniqueness: true

  validate :valid_document_format

  private

  def valid_document_format
    return if document.blank?

    unless CPF.valid?(document) || CNPJ.valid?(document)
      errors.add(:document, "deve ser um CPF ou CNPJ válido")
    end
  end
end
