# Cancelar um pedido pago sobrescrevia a entrada do caixa por uma saída, deixando o saldo negativo.
# Pedido pago: recria a entrada (saída de cancelamento fica). Pedido nunca pago: remove a saída solta.
class RepairCancelledOrderCashTransactions < ActiveRecord::Migration[8.0]
  PAYMENT_KINDS = {
    "cash" => :order_cash, "debit" => :order_debit, "credit" => :order_credit,
    "manual_pix" => :order_pix, "asaas_pix" => :order_pix,
    "store_credit" => :order_store_credit, "food_voucher" => :order_food_voucher
  }.freeze

  def up
    Order.where(status: "cancelled").where.not(cash_register_transaction_id: nil).find_each do |order|
      transaction = order.cash_register_transaction
      next unless transaction&.order_canceled?

      kind = PAYMENT_KINDS[order.payment_method.to_s]
      if order.paid_at.present? && kind
        CashRegisterTransaction.create!(
          cash_register_id: transaction.cash_register_id, kind: kind, amount: transaction.amount,
          description: "Pagamento do pedido ##{order.id}", created_at: order.paid_at, updated_at: order.paid_at
        )
      elsif order.paid_at.blank?
        order.update_column(:cash_register_transaction_id, nil)
        transaction.delete
      end
    end
  end

  def down; end
end
