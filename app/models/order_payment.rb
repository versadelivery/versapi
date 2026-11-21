# Uma das formas de pagamento de um pedido dividido (2 formas). Pedido com forma única não tem linhas aqui.
class OrderPayment < ApplicationRecord
  belongs_to :order
  belongs_to :cash_register_transaction, optional: true

  enum :payment_method, Order.payment_methods

  validates :amount, numericality: { greater_than: 0 }
end
