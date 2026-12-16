class UsersController < ApplicationController
  before_action :forbid_owner_role_for_non_owner, only: [ :create, :update ]
  before_action :set_user, only: [ :update, :destroy ]
  before_action :forbid_non_owner_touching_owner, only: [ :update, :destroy ]

  def index
    users = current_shop.users
    render json: UserSerializer.new(users)
  end

  def show
    user = current_shop.users.find(params[:id])
    render json: UserSerializer.new(user)
  end

  def update
    new_role = user_params[:role]
    if @user.owner? && new_role.present? && new_role.to_s != "owner" && last_owner?(@user)
      return render json: { error: "A loja precisa ter ao menos um proprietário" }, status: :unprocessable_entity
    end

    result = Users::Organizers::Update.call(
      params: user_params,
      user_id: @user.id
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
    if @user.id == current_user.id
      return render json: { error: "Você não pode excluir o próprio usuário" }, status: :unprocessable_entity
    end

    if @user.owner? && last_owner?(@user)
      return render json: { error: "A loja precisa ter ao menos um proprietário" }, status: :unprocessable_entity
    end

    if @user.destroy
      render json: { message: "User deleted successfully" }, status: :ok
    else
      render json: { error: "User not found" }, status: :not_found
    end
  end

  private

  def set_user
    @user = current_shop.users.find(params[:id])
  end

  def forbid_owner_role_for_non_owner
    return if current_user.owner?
    return unless params.dig(:user, :role).to_s == "owner"

    render json: { error: "Acesso negado", code: "PERMISSION_DENIED" }, status: :forbidden
  end

  def forbid_non_owner_touching_owner
    return if current_user.owner?
    return unless @user.owner?

    render json: { error: "Acesso negado", code: "PERMISSION_DENIED" }, status: :forbidden
  end

  # true when no other owner would remain in the shop
  def last_owner?(user)
    !current_shop.users.owner.where.not(id: user.id).exists?
  end

  def user_params
    permitted = params.require(:user).permit(:name, :email, :password, :phone)
    role = params.dig(:user, :role)
    permitted[:role] = role if current_user.owner? && role.present?
    permitted[:permissions] = params.dig(:user, :permissions) if current_user.owner? && params[:user].key?(:permissions)
    permitted
  end
end
