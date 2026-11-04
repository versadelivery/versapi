class CatalogGroupsController < ApplicationController
  before_action :set_catalog_group, only: [ :destroy, :update ]
  before_action :ensure_category_belongs_to_shop, only: [ :create, :update ]

  def index
    result = CatalogGroups::Interactors::List.call(shop: current_shop)

    if result.success?
      render json: CatalogGroupSerializer.new(result.catalog_groups, params: { admin: true })
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def show
    catalog_group = current_shop.catalog_groups.find_by(id: params[:id])
    return render json: { error: "Catalog group not found" }, status: :not_found unless catalog_group

    render json: CatalogGroupSerializer.new(catalog_group, params: { admin: true })
  end

  def create
    result = CatalogGroups::Interactors::Create.call(
      shop: current_shop,
      params: catalog_group_params
    )

    if result.success?
      render json: CatalogGroupSerializer.new(result.catalog_group, params: { admin: true }), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    result = CatalogGroups::Interactors::Destroy.call(
      shop: current_shop,
      group: @catalog_group
    )

    if result.success?
      render json: { message: "Catalog group deleted successfully" }, status: :ok
    else
      render json: { error: result.error.to_s }, status: :unprocessable_entity
    end
  end

  def update
    result = CatalogGroups::Interactors::Update.call(
      shop: current_shop,
      group: @catalog_group,
      params: catalog_group_params
    )

    if result.success?
      render json: CatalogGroupSerializer.new(result.group, params: { admin: true }), status: :ok
    else
      render json: { error: result.error.to_s }, status: :unprocessable_entity
    end
  end

  def reorder
    result = CatalogGroups::Interactors::Reorder.call(
      shop: current_shop,
      ordered_ids: params[:ordered_ids]
    )

    if result.success?
      render json: { message: "Groups reordered successfully" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def catalog_group_params
    params.permit(:name, :description, :priority, :active, :catalog_category_id)
  end

  def set_catalog_group
    @catalog_group = current_shop.catalog_groups.find_by(id: params[:id])
    render json: { error: "Catalog group not found" }, status: :not_found unless @catalog_group
  end

  # categoria de outra loja amarraria o grupo ao estado (ativa/inativa) de um terceiro
  def ensure_category_belongs_to_shop
    category_id = params[:catalog_category_id]
    return if category_id.blank? || current_shop.catalog_categories.exists?(id: category_id)

    render json: { error: "Categoria não encontrada" }, status: :unprocessable_entity
  end
end
