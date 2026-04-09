class IngredientsController < ApplicationController
  before_action :set_ingredient, only: [ :show, :update, :destroy, :toggle_stock ]

  def index
    @ingredients = current_shop.ingredients.order(:name)
    render json: IngredientSerializer.new(@ingredients)
  end

  def show
    render json: IngredientSerializer.new(@ingredient)
  end

  def create
    @ingredient = current_shop.ingredients.new(ingredient_params)

    if @ingredient.save
      render json: IngredientSerializer.new(@ingredient), status: :created
    else
      render json: { error: @ingredient.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def update
    if @ingredient.update(ingredient_params)
      render json: IngredientSerializer.new(@ingredient)
    else
      render json: { error: @ingredient.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def destroy
    @ingredient.destroy
    head :no_content
  end

  def toggle_stock
    @ingredient.update!(in_stock: !@ingredient.in_stock)
    render json: IngredientSerializer.new(@ingredient)
  end

  private

  def set_ingredient
    @ingredient = current_shop.ingredients.find(params[:id])
  end

  def ingredient_params
    params.permit(:name, :in_stock)
  end
end
