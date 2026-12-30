class CatalogItemsController < ApplicationController
  BULK_LIMIT = 500

  before_action :set_catalog_item, only: [ :destroy, :update, :duplicate ]
  before_action :ensure_references_belong_to_shop, only: [ :create, :update ]

  def create
    result = CatalogItems::Interactors::Create.call(
      params: catalog_item_params
    )

    if result.success?
      render json: CatalogItemSerializer.new(result.catalog_item, params: { admin: true }), status: :created
    else
      render json: { error: result.error, fields: result.fields }, status: :unprocessable_entity
    end
  end

  def show
    catalog_item = CatalogItem.joins(:catalog_group)
                              .includes(:free_delivery_neighborhoods, catalog_item_steps: { catalog_item_step_options: { image_attachment: :blob } })
                              .where(catalog_groups: { shop_id: current_shop.id })
                              .find_by(id: params[:id])
    return render json: { error: "Catalog item not found" }, status: :not_found unless catalog_item

    # admin: o editor precisa das opções inativas e das fotos mesmo com a chave desligada
    render json: CatalogItemWithGroupSerializer.new(catalog_item, params: { admin: true })
  end

  def destroy
    result = CatalogItems::Interactors::Destroy.call(
      catalog_item: @catalog_item
    )

    if result.success?
      render json: { message: "Catalog item deleted successfully" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = CatalogItems::Interactors::Update.call(
      catalog_item: @catalog_item,
      params: catalog_item_params
    )

    if result.success?
      render json: CatalogItemSerializer.new(result.catalog_item, params: { admin: true }), status: :ok
    else
      render json: { error: result.error, fields: result.fields }, status: :unprocessable_entity
    end
  end

  def duplicate
    result = CatalogItems::Interactors::Duplicate.call(
      catalog_item: @catalog_item
    )

    if result.success?
      render json: CatalogItemSerializer.new(result.duplicated_item, params: { admin: true }), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def code_check
    result = CatalogItems::Interactors::CheckCodes.call(
      shop: current_shop,
      barcode: params[:barcode],
      scale_code: params[:scale_code],
      shared_code: params[:shared_code],
      except_id: params[:except_id]
    )

    render json: { barcode_item: result.barcode_item, scale_code_item: result.scale_code_item, taken_days: result.taken_days }
  end

  def reorder
    result = CatalogItems::Interactors::Reorder.call(
      shop: current_shop,
      catalog_group_id: params[:catalog_group_id],
      ordered_ids: params[:ordered_ids]
    )

    if result.success?
      render json: { message: "Items reordered successfully" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  # Ajuste R$: salva preco/ativo de varios itens de uma vez; se algum falhar, nada e salvo
  def bulk_update
    rows = params.permit(items: [ :id, :price, :active ]).fetch(:items, [])
    return render json: { error: "Envie de 1 a #{BULK_LIMIT} itens" }, status: :unprocessable_entity unless rows.is_a?(Array) && rows.size.between?(1, BULK_LIMIT)

    rows = rows.reverse.uniq { |row| row[:id].to_s }.reverse
    items = CatalogItem.joins(:catalog_group).where(catalog_groups: { shop_id: current_shop.id }, id: rows.map { |row| row[:id] }).index_by { |item| item.id.to_s }
    errors = {}

    CatalogItem.transaction do
      rows.each do |row|
        item = items[row[:id].to_s]
        next errors[row[:id]] = "Item não encontrado" unless item

        attrs = row.slice(:active)
        attrs[:price] = row[:price].presence if row.key?(:price)
        item.assign_attributes(attrs)
        item.price = nil if item.price.to_f.zero? && !item.active? # item sem preco guarda vazio, nunca 0,00

        errors[row[:id]] = CatalogItems::ErrorMessages.from_record(item)[:message] unless item.save
      end
      raise ActiveRecord::Rollback if errors.any?
    end

    return render json: { error: "Alguns itens não puderam ser salvos", errors: errors }, status: :unprocessable_entity if errors.any?

    render json: { updated: rows.size }
  end

  private

  def set_catalog_item
    @catalog_item = CatalogItem.joins(:catalog_group)
                               .where(catalog_groups: { shop_id: current_shop.id })
                               .find_by(id: params[:id])
    render json: { error: "Item não encontrado" }, status: :not_found unless @catalog_item
  end

  # Grupo, ingredientes e listas de complementos precisam ser da loja logada: sem isso era possível
  # mover/ligar itens a registros de outra loja só trocando os ids no request.
  def ensure_references_belong_to_shop
    if params[:catalog_group_id].present? && !current_shop.catalog_groups.exists?(id: params[:catalog_group_id])
      return render_invalid_reference(:catalog_group_id, "Grupo")
    end

    neighborhoods_scope = current_shop.shop_delivery_config&.shop_delivery_neighborhoods || ShopDeliveryNeighborhood.none

    {
      ingredient_ids: [ current_shop.ingredients, "Ingredientes" ],
      catalog_complement_group_ids: [ current_shop.catalog_complement_groups, "Listas de complementos" ],
      free_delivery_neighborhood_ids: [ neighborhoods_scope, "Bairros de frete grátis" ]
    }.each do |param, (scope, label)|
      ids = Array(params[param]).reject(&:blank?)
      next if ids.empty? || scope.where(id: ids).count == ids.uniq.size

      return render_invalid_reference(param, label, plural: true)
    end
  end

  def render_invalid_reference(field, label, plural: false)
    message = plural ? "não encontrado(s); recarregue a página e tente novamente" : "não encontrado"
    render json: { error: "#{label}: #{message}", fields: { field => [ message ] } }, status: :unprocessable_entity
  end

  def catalog_item_params
    params.permit(
      :name,
      :print_name,
      :active,
      :description,
      :image,
      :item_type,
      :price,
      :price_with_discount,
      :measure_interval,
      :min_weight,
      :max_weight,
      :priority,
      :catalog_group_id,
      :cost,
      :ncm_code,
      :prepare_methods_limit,
      :assembly_pricing_mode,
      :step_images_enabled,
      :assembly_print_label,
      :prepare_print_label,
      :extras_print_label,
      :barcode,
      :scale_code,
      :highlight,
      :sunday_active,
      :monday_active,
      :tuesday_active,
      :wednesday_active,
      :thursday_active,
      :friday_active,
      :saturday_active,
      :promotion_tag,
      :best_seller_tag,
      :new_tag,
      :available_delivery,
      :available_dine_in,
      :available_catalog,
      :available_pdv,
      :shared_code,
      :free_delivery_enabled,
      :free_delivery_scope,
      :free_delivery_max_distance_km,
      free_delivery_neighborhood_ids: [],
      catalog_complement_group_ids: [],
      ingredient_ids: [],
      catalog_item_extras_attributes: [ :id, :name, :price, :_destroy ],
      catalog_item_prepare_methods_attributes: [ :id, :name, :_destroy ],
      catalog_item_steps_attributes: [
        :id,
        :name,
        :description,
        :required,
        :print_label,
        :include_in_print,
        :position,
        :_destroy,
        catalog_item_step_options_attributes: [ :id, :name, :description, :price, :active, :position, :image, :_destroy ]
      ]
    )
  end
end
