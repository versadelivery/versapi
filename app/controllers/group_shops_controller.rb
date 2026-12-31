class GroupShopsController < ApplicationController
  def index
    shops = if current_user.master?
      current_group.shops.ordered.includes(:shop_delivery_config, :shop_working_schedules, :shop_schedule_config)
    else
      current_user.accessible_shops.includes(:shop_delivery_config, :shop_working_schedules, :shop_schedule_config)
    end

    render json: GroupShopSerializer.new(shops).serializable_hash.merge(meta: group_meta), status: :ok
  end

  def create
    result = Shops::Interactors::CreateBranch.call(
      group: current_group,
      shop_params: branch_params,
      clone_from_shop_id: clone_from_shop_id
    )

    if result.success?
      if result.requires_approval
        SuperAdmin.find_each do |super_admin|
          ShopMailer.new_registration(result.shop, super_admin).deliver_later
        end
      end

      render json: GroupShopSerializer.new(result.shop.reload).serializable_hash.merge(
        requires_approval: result.requires_approval,
        cloned_from_shop_id: result.source_shop&.id,
        meta: group_meta
      ), status: :created
    else
      render json: { error: result.error, code: result.code }.compact, status: :unprocessable_entity
    end
  end

  def update_status
    shop = current_group.shops.find_by(id: params[:id])
    return render json: { error: "Loja não encontrada" }, status: :not_found unless shop

    new_status = params[:status].to_s
    unless Shop.statuses.key?(new_status)
      return render json: { error: "Status inválido" }, status: :unprocessable_entity
    end

    if new_status == "published"
      if shop.blocked?
        return render json: { error: "Esta loja está bloqueada e não pode ser publicada.", code: "SHOP_BLOCKED" }, status: :unprocessable_entity
      end
      unless shop.approved?
        return render json: { error: "Esta loja aguarda aprovação do administrador antes de ser publicada.", code: "SHOP_NOT_APPROVED" }, status: :unprocessable_entity
      end
      if shop.address.blank? || shop.cellphone.blank?
        return render json: { error: "Preencha o endereço e o telefone/WhatsApp da loja antes de publicar.", code: "SHOP_NEEDS_REVIEW" }, status: :unprocessable_entity
      end
    end

    if shop.update(status: new_status)
      render json: GroupShopSerializer.new(shop.reload).serializable_hash.merge(meta: group_meta), status: :ok
    else
      render json: { error: shop.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def reorder
    raw_ids = params[:shop_ids]
    unless raw_ids.is_a?(Array) && raw_ids.any?
      return render json: { error: "Informe a lista de lojas para reordenar" }, status: :unprocessable_entity
    end

    shop_ids = raw_ids.map(&:to_i).uniq
    group_shops = current_group.shops.where(id: shop_ids).index_by(&:id)
    unless group_shops.size == shop_ids.size
      return render json: { error: "Uma ou mais lojas não pertencem a este grupo" }, status: :unprocessable_entity
    end

    ApplicationRecord.transaction do
      shop_ids.each_with_index do |shop_id, index|
        group_shops[shop_id].update_column(:display_order, index)
      end
    end

    shops = current_group.shops.ordered.includes(:shop_delivery_config, :shop_working_schedules, :shop_schedule_config)
    render json: GroupShopSerializer.new(shops).serializable_hash.merge(meta: group_meta), status: :ok
  end

  private

  def branch_params
    params.require(:shop).permit(
      :name, :slug, :cellphone, :address, :description, :email, :business_category,
      *Shop::ADDRESS_FIELDS
    )
  end

  def clone_from_shop_id
    params.dig(:shop, :clone_from_shop_id).presence || params[:clone_from_shop_id].presence
  end

  def group_meta
    active_count = current_group.active_shops_count
    {
      active_shops_count: active_count,
      max_auto_shops: ShopGroup::MAX_AUTO_SHOPS,
      next_requires_approval: active_count >= ShopGroup::MAX_AUTO_SHOPS
    }
  end
end
