class CatalogComplementGroupsController < ApplicationController
  before_action :set_catalog_complement_group, only: [ :show, :update, :destroy, :duplicate ]

  rescue_from ActiveRecord::InvalidForeignKey do
    render json: { error: "Não é possível excluir: esta opção já foi usada em pedidos." }, status: :unprocessable_entity
  end

  def index
    @catalog_complement_groups = current_shop.catalog_complement_groups.includes(:catalog_complement_options).order(:id)
    render json: CatalogComplementGroupSerializer.new(@catalog_complement_groups)
  end

  def show
    render json: CatalogComplementGroupSerializer.new(@catalog_complement_group)
  end

  def create
    @catalog_complement_group = current_shop.catalog_complement_groups.new(catalog_complement_group_params)

    if @catalog_complement_group.save
      render json: CatalogComplementGroupSerializer.new(@catalog_complement_group), status: :created
    else
      render json: { error: @catalog_complement_group.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def update
    if @catalog_complement_group.update(catalog_complement_group_params)
      render json: CatalogComplementGroupSerializer.new(@catalog_complement_group)
    else
      render json: { error: @catalog_complement_group.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def duplicate
    result = CatalogComplementGroups::Interactors::Duplicate.call(group: @catalog_complement_group)
    if result.success?
      render json: CatalogComplementGroupSerializer.new(result.duplicated_group), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    @catalog_complement_group.destroy
    head :no_content
  end

  private

  def set_catalog_complement_group
    @catalog_complement_group = current_shop.catalog_complement_groups.includes(:catalog_complement_options).find(params[:id])
  end

  def catalog_complement_group_params
    params.permit(
      :name,
      catalog_complement_options_attributes: [ :id, :name, :price, :position, :_destroy ]
    )
  end
end
