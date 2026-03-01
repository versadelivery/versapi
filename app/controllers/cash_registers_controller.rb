class CashRegistersController < ApplicationController
  def index
    cash_registers = current_shop.cash_registers.order(created_at: :desc)
    render json: CashRegisterSerializer.new(cash_registers)
  end

  def show
    cash_register = current_shop.cash_registers.find(params[:id])
    render json: CashRegisterSerializer.new(cash_register)
  end

  def open_cash_register
    if current_shop.current_cash_register
      render json: { error: "Cash register already opened" }, status: :unprocessable_entity
    else
      cash_register = current_shop.cash_registers.create!
      render json: CashRegisterSerializer.new(cash_register)
    end
  end

  def close_cash_register
    cash_register = current_shop.current_cash_register

    if cash_register
      cash_register.close_cash_register
      render json: CashRegisterSerializer.new(cash_register)
    else
      render json: { error: "Cash register not found" }, status: :not_found
    end
  end

  def manual_entry
    cash_register = current_shop.current_cash_register

    if cash_register
      cash_register.cash_register_transactions.create!(
        kind: params[:kind],
        amount: params[:amount],
        description: params[:description]
      )
      render json: CashRegisterSerializer.new(cash_register.reload)
    else
      render json: { error: "Cash register not found" }, status: :not_found
    end
  end
end
