class ShopPaymentConfig < ApplicationRecord
  belongs_to :shop

  validates :shop_id, uniqueness: true

  ORDERABLE_METHODS = %w[cash credit debit food_voucher store_credit manual_pix].freeze
  before_validation { self.payment_methods_order = Array(payment_methods_order).map(&:to_s).uniq & ORDERABLE_METHODS }

  enum :cash_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :cash_adjustment
  enum :cash_value_type, { fixed: 0, percentage: 1 }, prefix: :cash_value
  enum :debit_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :debit_adjustment
  enum :debit_value_type, { fixed: 0, percentage: 1 }, prefix: :debit_value
  enum :credit_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :credit_adjustment
  enum :credit_value_type, { fixed: 0, percentage: 1 }, prefix: :credit_value
  enum :manual_pix_payment_moment, { on_delivery: 0, on_order: 1 }, prefix: :manual_pix_moment
  enum :manual_pix_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :manual_pix_adjustment
  enum :manual_pix_value_type, { fixed: 0, percentage: 1 }, prefix: :manual_pix_value
  enum :asaas_pix_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :asaas_pix_adjustment
  enum :asaas_pix_value_type, { fixed: 0, percentage: 1 }, prefix: :asaas_pix_value
  enum :store_credit_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :store_credit_adjustment
  enum :store_credit_value_type, { fixed: 0, percentage: 1 }, prefix: :store_credit_value
  enum :food_voucher_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :food_voucher_adjustment
  enum :food_voucher_value_type, { fixed: 0, percentage: 1 }, prefix: :food_voucher_value

  validates :cash_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :debit_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :credit_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :manual_pix_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :asaas_pix_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :store_credit_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :food_voucher_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validates :service_fee_percentage, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :asaas_pix_expiration_minutes, numericality: { greater_than: 0, less_than_or_equal_to: 1440 }
  validates :pix_key, presence: true, if: -> { manual_pix? && manual_pix_moment_on_order? }
  validates :asaas_api_key, presence: true, if: :asaas_pix?
  validate :valid_asaas_document, if: -> { asaas_document.present? }

  def adjustment_for(payment_method)
    method = payment_method.to_s
    return { adjustment_type: "none", adjustment_value: 0, value_type: "fixed" } unless respond_to?("#{method}_adjustment_type")

    {
      adjustment_type: send(:"#{method}_adjustment_type"),
      adjustment_value: send(:"#{method}_adjustment_value"),
      value_type: send(:"#{method}_value_type")
    }
  end

  private

  def valid_asaas_document
    unless CPF.valid?(asaas_document) || CNPJ.valid?(asaas_document)
      errors.add(:asaas_document, "deve ser um CPF ou CNPJ válido")
    end
  end
end
