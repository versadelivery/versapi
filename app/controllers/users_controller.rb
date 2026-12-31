class UsersController < ApplicationController
  before_action :forbid_privileged_role_or_multi_shop_for_non_master, only: [ :create, :update ]
  before_action :set_user, only: [ :update, :destroy ]
  before_action :forbid_non_master_touching_privileged, only: [ :update, :destroy ]

  def index
    users = current_shop.accessible_users.includes(:group_memberships, :shop_memberships).order(:id)
    render json: UserSerializer.new(users, params: { active_shop: current_shop })
  end

  def show
    user = current_shop.accessible_users.find(params[:id])
    render json: UserSerializer.new(user, params: { active_shop: current_shop })
  end

  def update
    new_role = user_params[:role]
    if @user.master? && new_role.present? && new_role.to_s != "owner" && last_master?(@user)
      return render json: { error: "A loja precisa ter ao menos um proprietário" }, status: :unprocessable_entity
    end

    result = Users::Organizers::Update.call(
      params: user_params,
      user_id: @user.id,
      group: current_group,
      shop: current_shop,
      shop_ids: resolved_shop_ids(for_update: true)
    )

    if result.success?
      render json: UserSerializer.new(result.user, params: { active_shop: current_shop }), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def create
    result = Users::Organizers::Create.call(
      params: user_params,
      group: current_group,
      shop_id: current_shop.id,
      shop_ids: resolved_shop_ids(for_update: false)
    )

    if result.success?
      render json: UserSerializer.new(result.user, params: { active_shop: current_shop }), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    if @user.id == current_user.id
      return render json: { error: "Você não pode excluir o próprio usuário" }, status: :unprocessable_entity
    end

    if @user.master? && last_master?(@user)
      return render json: { error: "A loja precisa ter ao menos um proprietário" }, status: :unprocessable_entity
    end

    # Se um gerente/não-master remover um funcionário que também atua em outras filiais, remove apenas o vínculo desta loja
    if !current_user.master? && @user.shop_memberships.where.not(shop_id: current_shop.id).exists?
      @user.shop_memberships.where(shop_id: current_shop.id).destroy_all
      remaining_shop_id = @user.shop_memberships.order(:id).pick(:shop_id)
      @user.update_column(:shop_id, remaining_shop_id) if @user.shop_id == current_shop.id
      return render json: { message: "User removed from shop successfully" }, status: :ok
    end

    if @user.destroy
      render json: { message: "User deleted successfully" }, status: :ok
    else
      render json: { error: "User not found" }, status: :not_found
    end
  end

  private

  def set_user
    @user = current_shop.accessible_users.find(params[:id])
  end

  def acting_as_manager?
    !current_user.master? && current_membership&.manager?
  end

  def forbid_privileged_role_or_multi_shop_for_non_master
    return if current_user.master?

    requested_role = params.dig(:user, :role).to_s
    if %w[owner manager].include?(requested_role)
      return render json: { error: "Acesso negado", code: "PERMISSION_DENIED" }, status: :forbidden
    end

    if params[:user]&.key?(:shop_ids)
      ids = Array(params.dig(:user, :shop_ids)).reject(&:blank?).map(&:to_i).uniq
      if ids.any? && ids != [ current_shop.id ]
        return render json: { error: "Acesso negado", code: "PERMISSION_DENIED" }, status: :forbidden
      end
    end
  end

  def forbid_non_master_touching_privileged
    return if current_user.master?

    target_is_privileged = @user.master? || @user.manager? || @user.membership_for(current_shop)&.manager?
    return unless target_is_privileged

    render json: { error: "Acesso negado", code: "PERMISSION_DENIED" }, status: :forbidden
  end

  # true when no other master would remain in the group
  def last_master?(user)
    !current_group.group_memberships.master.where.not(user_id: user.id).exists?
  end

  def resolved_shop_ids(for_update:)
    return nil unless current_user.master? || !for_update

    if current_user.master?
      if params[:user]&.key?(:shop_ids)
        Array(params.dig(:user, :shop_ids)).reject(&:blank?).map(&:to_i).uniq
      elsif !for_update
        [ current_shop.id ]
      end
    else
      [ current_shop.id ]
    end
  end

  def user_params
    permitted = params.require(:user).permit(:name, :email, :password, :phone)
    role = params.dig(:user, :role)

    if current_user.master?
      permitted[:role] = role if role.present?
      permitted[:permissions] = params.dig(:user, :permissions) if params[:user].key?(:permissions)
    elsif acting_as_manager?
      if role.present? && %w[employee delivery_man external_delivery_man].include?(role.to_s)
        permitted[:role] = role
      end
      if params[:user].key?(:permissions)
        perms = Array(params.dig(:user, :permissions)).map(&:to_s) - [ "finance.view" ]
        permitted[:permissions] = perms
      end
    end

    permitted
  end
end
