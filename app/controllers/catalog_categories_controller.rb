class CatalogCategoriesController < ApplicationController
  before_action :set_catalog_category, only: [ :show, :update, :destroy ]

  def index
    categories = current_shop.catalog_categories.order(priority: :desc, created_at: :asc)
    render json: CatalogCategorySerializer.new(categories, params: { admin: true, with_groups: false })
  end

  def show
    render json: CatalogCategorySerializer.new(@catalog_category, params: { admin: true, with_groups: false })
  end

  def create
    category = current_shop.catalog_categories.new(catalog_category_params)
    if category.save
      render json: CatalogCategorySerializer.new(category, params: { admin: true, with_groups: false }), status: :created
    else
      render_category_errors(category)
    end
  end

  def update
    attributes = catalog_category_params
    # Junto do resto da gravação: se ela for recusada, a foto atual continua lá
    attributes[:image] = nil if params[:remove_image].to_s == "true" && params[:image].blank?

    if @catalog_category.update(attributes)
      render json: CatalogCategorySerializer.new(@catalog_category, params: { admin: true, with_groups: false })
    else
      render_category_errors(@catalog_category)
    end
  end

  def destroy
    @catalog_category.destroy!
    render json: { message: "Catalog category deleted successfully" }
  end

  def reorder
    ordered_ids = Array(params[:ordered_ids]).map(&:to_i)
    categories = current_shop.catalog_categories.where(id: ordered_ids).index_by(&:id)
    if categories.size != ordered_ids.size
      return render json: { error: "Some category IDs do not belong to this shop" }, status: :unprocessable_entity
    end

    ordered_ids.each_with_index do |id, index|
      categories[id].update_column(:priority, ordered_ids.length - index)
    end
    render json: { message: "Categories reordered successfully" }
  end

  private

  def render_category_errors(category)
    render json: { error: CatalogItems::ErrorMessages.from_record(category)[:message] }, status: :unprocessable_entity
  end

  def set_catalog_category
    @catalog_category = current_shop.catalog_categories.find_by(id: params[:id])
    render json: { error: "Categoria não encontrada" }, status: :not_found unless @catalog_category
  end

  def catalog_category_params
    params.permit(:name, :description, :priority, :active,
                  :sunday_active, :monday_active, :tuesday_active, :wednesday_active, :thursday_active, :friday_active, :saturday_active, :image)
  end
end
