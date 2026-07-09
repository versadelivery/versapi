class UsersController < ApplicationController
  def index
    users = current_shop.users
    render json: UserSerializer.new(users)
  end

  def show
    user = current_shop.users.find(params[:id])
    render json: UserSerializer.new(user)
  end

  def update
    result = Users::Organizers::Update.call(
      params: user_params,
      user_id: params[:id]
    )

    if result.success?
      render json: UserSerializer.new(result.user), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def create
    result = Users::Organizers::Create.call(params: user_params, shop_id: current_shop.id)

    if result.success?
      render json: UserSerializer.new(result.user), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    user = current_shop.users.find(params[:id])
    if user.destroy
      render json: { message: "User deleted successfully" }, status: :ok
    else
      render json: { error: "User not found" }, status: :not_found
    end
  end

  private

  def user_params
    permitted = params.require(:user).permit(:name, :email, :password)
    role = params.dig(:user, :role)
    permitted[:role] = role if current_user.owner? && role.present?
    permitted[:permissions] = params.dig(:user, :permissions) if current_user.owner? && params[:user].key?(:permissions)
    permitted
  end
end
