class TableSessionsController < ApplicationController
  before_action :set_table_session, only: [ :show, :close ]

  def index
    result = TableSessions::Interactors::List.call(
      shop: current_shop,
      params: filter_params
    )

    if result.success?
      render json: TableSessionSerializer.new(result.table_sessions)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def show
    render json: TableSessionSerializer.new(@table_session)
  end

  def open
    result = TableSessions::Interactors::Open.call(
      shop: current_shop,
      user: current_user,
      params: open_params
    )

    if result.success?
      render json: TableSessionSerializer.new(result.table_session), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def close
    result = TableSessions::Interactors::Close.call(
      shop: current_shop,
      user: current_user,
      table_session: @table_session,
      params: close_params
    )

    if result.success?
      render json: TableSessionSerializer.new(@table_session.reload), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def open_params
    params.permit(:table_id, :customer_name, :customer_count, :notes)
  end

  def close_params
    params.permit(:total_amount, :notes, :payment_method)
  end

  def filter_params
    params.permit(:status, :table_id, :start_date, :end_date)
  end

  def set_table_session
    @table_session = current_shop.table_sessions.find_by(id: params[:id])
    render json: { error: "Table session not found" }, status: :not_found unless @table_session
  end
end
