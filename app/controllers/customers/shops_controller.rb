class Customers::ShopsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :show, :index ]

  def index
    @shops = Shop.publicly_listed.includes(:group).select(:id, :group_id, :slug, :name, :updated_at)

    render json: {
      data: @shops.map do |shop|
        {
          id: shop.slug,
          type: "shop",
          attributes: {
            slug: shop.slug,
            group_slug: shop.group&.slug,
            name: shop.name,
            updated_at: shop.updated_at
          }
        }
      end
    }
  end

  def show
    @shop = resolve_legacy_shop(params[:id])

    if @shop.blank?
      render json: { error: "Loja não encontrada", code: "SHOP_NOT_FOUND" }, status: :not_found
      return
    end

    if @shop.group&.suspended?
      render json: { error: "Loja temporariamente indisponível.", code: "GROUP_SUSPENDED" }, status: :forbidden
      return
    end

    unless @shop.approved?
      render json: { error: "Esta loja está temporariamente indisponível", code: "shop_not_approved" }, status: :forbidden
      return
    end

    if @shop.blocked?
      render json: { error: "Esta loja está temporariamente indisponível", code: "SHOP_BLOCKED" }, status: :forbidden
      return
    end

    if @shop.draft? || @shop.archived?
      render json: { error: "Loja não encontrada", code: "SHOP_NOT_FOUND" }, status: :not_found
      return
    end

    render json: ShopSerializer.new(@shop)
  end

  private

  def resolve_legacy_shop(identifier)
    if identifier.to_s.match?(/\A\d+\z/)
      Shop.find_by(id: identifier)
    else
      group = begin
        ShopGroup.friendly.find(identifier)
      rescue ActiveRecord::RecordNotFound
        nil
      end
      if group
        return group.published_shops.first || group.shops.where(status: :paused).first || group.primary_shop
      end

      Shop.friendly.find(identifier)
    end
  rescue ActiveRecord::RecordNotFound
    nil
  end
end
