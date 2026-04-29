class TablesController < ApplicationController
  before_action :set_table, only: [ :show, :update, :destroy ]

  def index
    result = Tables::Interactors::List.call(shop: current_shop)

    if result.success?
      render json: TableSerializer.new(result.tables)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def show
    render json: TableSerializer.new(@table)
  end

  def create
    result = Tables::Interactors::Create.call(
      shop: current_shop,
      params: table_params
    )

    if result.success?
      render json: TableSerializer.new(result.table), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = Tables::Interactors::Update.call(
      shop: current_shop,
      table: @table,
      params: table_params
    )

    if result.success?
      render json: TableSerializer.new(@table.reload), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    result = Tables::Interactors::Destroy.call(
      shop: current_shop,
      table: @table
    )

    if result.success?
      render json: { message: "Table deleted successfully" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update_positions
    result = Tables::Interactors::UpdatePositions.call(
      shop: current_shop,
      positions: positions_params
    )

    if result.success?
      render json: { message: "Positions updated successfully" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def table_params
    params.permit(:number, :label, :capacity, :position_x, :position_y, :active, :shape)
  end

  def positions_params
    params.require(:positions).map { |p| p.permit(:id, :position_x, :position_y) }
  end

  def set_table
    @table = current_shop.tables.find_by(id: params[:id])
    render json: { error: "Table not found" }, status: :not_found unless @table
  end
end
