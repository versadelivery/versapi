class CatalogItemsController < ApplicationController
  before_action :set_catalog_group

  def create
    result = CatalogItems::Interactors::Create.call(
      params: catalog_item_params,
      catalog_group: @catalog_group
    )

    if result.success?
      render json: CatalogItemSerializer.new(result.catalog_item), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def set_catalog_group
    @catalog_group = CatalogGroup.find(params[:catalog_group_id])
  end

  def catalog_item_params
    params.permit(
      :name,
      :description,
      :image,
      :item_type,
      :unit_of_measurement,
      :price,
      :price_with_discount,
      :measure_interval,
      :min_weight,
      :max_weight,
      :priority,
      :catalog_group_id,
      catalog_item_extras_attributes: [ :name, :price ],
      catalog_item_prepare_methods_attributes: [ :name ],
      catalog_item_steps_attributes: [
        :name,
        catalog_item_step_options_attributes: [ :name ]
      ]
    )
  end
end
