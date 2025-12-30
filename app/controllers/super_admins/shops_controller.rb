module SuperAdmins
  class ShopsController < ApplicationController
    skip_before_action :authenticate_request!

    def index
      shops = Shop.includes(:users).order(created_at: :desc)
      render json: ShopListSerializer.new(shops).serializable_hash, status: :ok
    end
  end
end
