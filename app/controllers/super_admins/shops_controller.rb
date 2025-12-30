module SuperAdmins
  class ShopsController < ApplicationController
    skip_before_action :authenticate_request!

    def index
      shops = Shop.includes(:users).order(created_at: :desc)
      render json: ShopListSerializer.new(shops).serializable_hash, status: :ok
    end

    def approve
      shop = Shop.find(params[:id])
      shop.update!(approved: true, approved_at: Time.current)
      render json: ShopListSerializer.new(shop).serializable_hash, status: :ok
    end

    def disapprove
      shop = Shop.find(params[:id])
      shop.update!(approved: false, approved_at: nil)
      render json: ShopListSerializer.new(shop).serializable_hash, status: :ok
    end
  end
end
