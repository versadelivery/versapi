class CatalogTemplatesController < ApplicationController
  def show
    render json: { categories: CatalogTemplates::Template.tree }
  end

  # selection: { "categoria-key" => { "grupo-key" => ["item-key", ...] } }
  def apply
    raw = params[:selection]
    return render json: { error: "Seleção inválida" }, status: :unprocessable_entity if raw.present? && !raw.respond_to?(:permit)

    selection = raw.present? ? raw.permit!.to_h : {}
    return render json: { error: "Seleção inválida" }, status: :unprocessable_entity unless selection.values.all? { |groups| groups.blank? || groups.is_a?(Hash) }

    created = CatalogTemplates::Apply.call(shop: current_shop, selection: selection)
    render json: created
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.join(", ") }, status: :unprocessable_entity
  rescue ActiveRecord::RecordNotUnique
    render json: { error: "O template já está sendo aplicado. Tente novamente." }, status: :conflict
  end
end
