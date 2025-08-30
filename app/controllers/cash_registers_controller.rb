class CashRegistersController < ApplicationController
  def index
    cash_registers = CashRegister.all
    render json: CashRegisterSerializer.new(cash_registers)
  end

  def show
    cash_register = CashRegister.find(params[:id])
    render json: CashRegisterSerializer.new(cash_register)
  end

  def open_cash_register
    if current_shop.current_cash_register
      render json: { error: "Cash register already opened" }, status: :unprocessable_entity
    else
      cash_register = current_shop.cash_registers.create
      render json: CashRegisterSerializer.new(cash_register)
    end
  end

  def close_cash_register
    if current_shop.current_cash_register
      current_shop.current_cash_register.close_cash_register
      render json: CashRegisterSerializer.new(current_shop.current_cash_register)
    else
      render json: { error: "Cash register not found" }, status: :not_found
    end
  end

  def manual_entry
    if current_shop.current_cash_register
      current_shop.current_cash_register.cash_register_transactions.create(kind: params[:kind], amount: params[:amount], description: params[:description])
      render json: CashRegisterSerializer.new(current_shop.current_cash_register)
    else
      render json: { error: "Cash register not found" }, status: :not_found
    end
  end

  private

  def cash_register_params
    params.require(:cash_register).permit(:opened_at, :closed_at)
  end
end
