class ShopBillingConfig < ApplicationRecord
  belongs_to :shop

  validates :document, presence: true
  validates :billing_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :shop_id, uniqueness: true

  validate :valid_document_format

  private

  def valid_document_format
    return if document.blank?

    clean_doc = document.to_s.gsub(/\D/, "")
    unless [ 11, 14 ].include?(clean_doc.length)
      errors.add(:document, "deve ser um CPF (11 digitos) ou CNPJ (14 digitos) valido")
    end
  end
end
