class ShopWorkingSchedulesController < ApplicationController
  def index
    schedules = current_shop.shop_working_schedules.includes(:days).order(:created_at)
    render json: ShopWorkingScheduleSerializer.new(schedules)
  end

  def create
    result = ShopWorkingSchedules::Interactors::Create.call(
      params: working_schedule_create_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopWorkingScheduleSerializer.new(result.shop_working_schedule), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = ShopWorkingSchedules::Interactors::Update.call(
      id: params[:id],
      params: working_schedule_update_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopWorkingScheduleSerializer.new(result.shop_working_schedule)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    result = ShopWorkingSchedules::Interactors::Destroy.call(
      id: params[:id],
      shop: current_shop
    )

    if result.success?
      head :no_content
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def working_schedule_create_params
    params.require(:shop_working_schedule).permit(:name, :active)
  end

  def working_schedule_update_params
    params.require(:shop_working_schedule).permit(
      :name,
      :active,
      days: [ :id, :day_of_week, :active, :open, :close, :second_open, :second_close ]
    )
  end
end
