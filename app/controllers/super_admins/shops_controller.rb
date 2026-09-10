module SuperAdmins
  class ShopsController < BaseController
    def index
      shops = Shop.includes(:users, :referred_by_shop).order(created_at: :desc)
      render json: ShopListSerializer.new(shops).serializable_hash, status: :ok
    end

    def approve
      shop = Shop.find(params[:id])
      shop.update!(approved: true, approved_at: Time.current)

      ActionCable.server.broadcast("shop_status_#{shop.id}", { event: "approved" })
      ShopMailer.approved(shop).deliver_later

      render json: ShopListSerializer.new(shop).serializable_hash, status: :ok
    end

    def disapprove
      shop = Shop.find(params[:id])
      shop.update!(approved: false, approved_at: nil)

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
      shop = Shop.includes(:users).find(params[:id])
      owner = shop.users.find_by(role: :owner)

      return render json: { error: "Dono da loja não encontrado" }, status: :not_found if owner.nil?

      result = Auth::Jwt::EncodeToken.call(
        user: owner,
        impersonated_by_super_admin_id: current_super_admin.id
      )

      if result.success?
        render json: UserSerializer.new(owner).serializable_hash.merge(token: result.token), status: :ok
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
