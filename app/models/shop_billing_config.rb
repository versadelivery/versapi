class ShopBillingConfig < ApplicationRecord
  belongs_to :shop

  validates :document, presence: true
  validates :billing_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :shop_id, uniqueness: true

  validate :valid_cnpj_format

  private

  def valid_cnpj_format
    return if document.blank?

    unless CNPJ.valid?(document)
      errors.add(:document, "deve ser um CNPJ válido")
    end
  end
end
