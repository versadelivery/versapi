class ShopsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :create ]

  def show
    if current_shop.present?
      render json: ReducedShopSerializer.new(current_shop)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end

  def create
    result = Shops::Organizers::Create.call(
      shop_params: shop_params,
      user_params: user_params,
      billing_config_params: billing_config_params,
      shop_location: shop_location_params,
      referral_code: params[:referral_code].presence
    )

    if result.success?
      SuperAdmin.find_each do |super_admin|
        ShopMailer.new_registration(result.shop, super_admin).deliver_later
      end
      render json: { token: result.token }, status: :created
    else
      render json: { error: result.error, code: result.code, field: result.field }.compact, status: :unprocessable_entity
    end
  end

  def update
    result = Shops::Interactors::Update.call(
      params: shop_params,
      shop: current_shop
    )

    if result.success?
      render json: ReducedShopSerializer.new(result.shop)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def status
    if current_shop.present?
      render json: {
        data: {
          id: current_shop.id,
          type: "shop_status",
          attributes: current_shop.shop_status
        }
      }
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end

  private

  def shop_params
    permitted = params.require(:shop).permit(:name, :slug, :cellphone, :address, :description, :image, :email, :whatsapp_order_confirmation_template, :auto_accept_orders, :auto_open_cash_register, :auto_open_cash_register_time,
                                 :welcome_message, :banner_text, :banner_active, :header_color, :background_color, :group_color, :catalog_layout, :accent_color, :status_text_color, :admin_banner, :remove_admin_banner,
                                 :estimated_prep_time, :estimated_delivery_time, :business_category, :default_delivery_person_id,
                                 :barcode_not_found_action, :scale_label_mode,
                                 :scheduling_mode, :scheduling_min_lead_minutes, :scheduling_max_days, :scheduling_slot_minutes,
                                 :address_street, :address_number, :address_complement, :address_neighborhood, :address_city, :address_state)
    permitted.delete(:business_category) if permitted[:business_category].blank?
    permitted.delete(:image) if permitted[:image].blank?
    permitted
  end

  # Pin escolhido no mapa durante o cadastro (opcional)
  def shop_location_params
    location = params[:shop_location]
    location.respond_to?(:permit) ? location.permit(:latitude, :longitude, :address) : {}
  end

  def user_params
    params.require(:shop_user).permit(:name, :email, :password)
  end

  def billing_config_params
    params.require(:shop_billing_config).permit(:document, :billing_email)
  end
end
