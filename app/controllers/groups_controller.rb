class GroupsController < ApplicationController
  def show
    render json: ShopGroupSerializer.new(current_group).serializable_hash, status: :ok
  end

  def update
    if current_group.update(group_params)
      render json: ShopGroupSerializer.new(current_group.reload).serializable_hash, status: :ok
    else
      render json: { error: current_group.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  private

  def group_params
    source = params[:group].presence || params[:shop_group].presence || params
    source.permit(:name, :slug)
  end
end
