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
  end
end
