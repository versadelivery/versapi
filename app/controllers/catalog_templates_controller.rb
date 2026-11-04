class CatalogTemplatesController < ApplicationController
  def show
    render json: { categories: CatalogTemplates::Template.tree }
  end

  # selection: { "categoria-key" => { "grupo-key" => ["item-key", ...] } }
  def apply
    selection = selection_param
    return render json: { error: "Seleção inválida" }, status: :unprocessable_entity if selection.nil?

    created = CatalogTemplates::Apply.call(shop: current_shop, selection: selection)
    render json: created
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.join(", ") }, status: :unprocessable_entity
  rescue ActiveRecord::RecordNotUnique
    render json: { error: "O template já está sendo aplicado. Tente novamente." }, status: :conflict
  end

  private

  # Chaves dinamicas (categoria/grupo), entao nao ha lista fixa para permit.
  # Reconstroi so Hash/Array/String; nil quando a forma e invalida.
  def selection_param
    raw = params[:selection]
    return {} if raw.blank?
    return nil unless raw.respond_to?(:each_pair)

    raw.each_pair.to_h do |category, groups|
      return nil unless groups.blank? || groups.respond_to?(:each_pair)

      picked = groups.blank? ? {} : groups.each_pair.to_h { |group, items| [ group.to_s, Array.wrap(items).map(&:to_s) ] }
      [ category.to_s, picked ]
    end
  end
end
