class UsersController < ApplicationController
  def index
    users = User.all
    render json: UserSerializer.new(users)
  end

  def create
    result = Users::Organizers::Create.call(params: user_params)

    if result.success?
      render json: UserSerializer.new(result.user), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :email, :password, :role)
  end
end