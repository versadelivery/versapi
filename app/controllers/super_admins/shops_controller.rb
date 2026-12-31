module SuperAdmins
  class ShopsController < BaseController
    def index
      shops = Shop.includes(:referred_by_shop, group: [ :referred_by_group, :masters, :shops ]).order(created_at: :desc)
      render json: ShopListSerializer.new(shops).serializable_hash, status: :ok
    end

    def update
      shop = Shop.find(params[:id])

      respond_with_shop(Shops::Interactors::AdminUpdate.call(shop: shop, shop_params: shop_params, owner_params: owner_params))
    end

    def block
      shop = Shop.find(params[:id])

      respond_with_shop(Shops::Interactors::Block.call(shop: shop, reason: params[:reason]))
    end

    def unblock
      shop = Shop.find(params[:id])

      respond_with_shop(Shops::Interactors::Unblock.call(shop: shop))
    end

    def referrer
      shop = Shop.find(params[:id])

      respond_with_shop(Shops::Interactors::AssignReferrer.call(shop: shop, referrer_shop_id: params[:referrer_shop_id]))
    end

    def approve
      shop = Shop.find(params[:id])
      attrs = { approved: true, approved_at: Time.current }
      # Primeira loja de cadastro novo nasce rascunho e vai a publicada na aprovação;
      # 4ª+ filial criada no painel fica em rascunho para o Master revisar antes de publicar.
      attrs[:status] = :published if shop.draft? && !shop.pending_branch_approval?

      return render_blocked unless update_unless_blocked(shop, attrs)

      ActionCable.server.broadcast("shop_status_#{shop.id}", { event: "approved" })
      ShopMailer.approved(shop).deliver_later

      render json: ShopListSerializer.new(shop).serializable_hash, status: :ok
    end

    def disapprove
      shop = Shop.find(params[:id])
      return render_blocked unless update_unless_blocked(shop, approved: false, approved_at: nil)

      ActionCable.server.broadcast("shop_status_#{shop.id}", { event: "disapproved" })

      render json: ShopListSerializer.new(shop).serializable_hash, status: :ok
    end

    def commissions_block
      shop = Shop.find(params[:id])
      reason = params[:reason].presence || "Bloqueio manual pelo super-admin"
      shop.block_commissions!(reason)
      render json: { message: "Comissões bloqueadas para #{shop.name}" }, status: :ok
    end

    def commissions_unblock
      shop = Shop.find(params[:id])
      shop.unblock_commissions!
      render json: { message: "Comissões desbloqueadas para #{shop.name}" }, status: :ok
    end

    def impersonate
      shop = Shop.includes(:users, group: :masters).find(params[:id])
      owner = shop.main_owner

      return render json: { error: "Dono da loja não encontrado" }, status: :not_found if owner.nil?

      result = Auth::Jwt::EncodeToken.call(
        user: owner,
        impersonated_by_super_admin_id: current_super_admin.id
      )

      if result.success?
        render json: UserSerializer.new(owner, params: { active_shop: shop }).serializable_hash.merge(
          token: result.token,
          active_shop_id: shop.id
        ), status: :ok
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end

    private

    def shop_params
      params.fetch(:shop, {}).permit(:name, :cellphone, *Shop::ADDRESS_FIELDS)
    end

    def owner_params
      params.fetch(:owner, {}).permit(:name, :email, :phone)
    end

    def respond_with_shop(result)
      return render json: { error: result.error }, status: :unprocessable_entity unless result.success?

      render json: ShopListSerializer.new(result.shop.reload).serializable_hash, status: :ok
    end

    # Com lock: um bloqueio simultâneo não pode ser desfeito por aprovar/desativar
    def update_unless_blocked(shop, attributes)
      shop.with_lock do
        next false if shop.blocked?

        shop.update!(attributes)
      end
    end

    def render_blocked
      render json: { error: "Loja bloqueada. Desbloqueie antes." }, status: :unprocessable_entity
    end
  end
end
