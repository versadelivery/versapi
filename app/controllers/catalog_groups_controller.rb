class CatalogGroupsController < ApplicationController
  def index
    result = CatalogGroups::Interactors::List.call(shop: current_shop)

    if result.success?
      render json: CatalogGroupSerializer.new(result.catalog_groups)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def create
    result = CatalogGroups::Interactors::Create.call(
      shop: current_shop,
      params: catalog_group_params
    )

    if result.success?
      render json: CatalogGroupSerializer.new(result.catalog_group), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def catalog_group_params
    params.permit(:name, :description, :priority, :image)
  end
end
