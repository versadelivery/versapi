module Reports
  module Interactors
    class CalculatePriceModifications
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      FIELD_LABELS = { "price" => "Preço", "price_with_discount" => "Preço promocional" }.freeze

      def call
        validate_params!

        audits = fetch_audits(Date.parse(start_date), Date.parse(end_date))

        context.modifications = build_modifications(audits)
        context.summary = build_summary(audits)
      rescue ArgumentError => e
        capture_and_fail!(e, message: "Formato de data inválido: #{e.message}")
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_params!
        context.fail!(error: "Shop é obrigatório") if shop.nil?
        context.fail!(error: "Data de início é obrigatória") if start_date.blank?
        context.fail!(error: "Data de fim é obrigatória") if end_date.blank?
      end

      def fetch_audits(range_start, range_end)
        Audited::Audit
          .where(auditable_type: "CatalogItem", action: "update")
          .where(auditable_id: CatalogItem.joins(:catalog_group).where(catalog_groups: { shop_id: shop.id }).select(:id))
          .where(created_at: range_start.beginning_of_day..range_end.end_of_day)
          .includes(:user)
          .order(created_at: :desc)
      end

      # Uma linha por campo de preço alterado
      def build_modifications(audits)
        names = CatalogItem.where(id: audits.map(&:auditable_id)).pluck(:id, :name).to_h

        audits.flat_map do |audit|
          audit.audited_changes.slice(*FIELD_LABELS.keys).map do |field, (old_value, new_value)|
            {
              item_id: audit.auditable_id,
              date_label: audit.created_at.strftime("%d/%m/%Y %H:%M"),
              item_name: audit.comment.presence || names[audit.auditable_id] || "Item removido",
              field: FIELD_LABELS[field],
              old_price: old_value&.to_f,
              new_price: new_value&.to_f,
              user_name: audit.user&.name || "Sistema"
            }
          end
        end
      end

      def build_summary(audits)
        rows = build_modifications(audits)
        {
          total_modifications: rows.size,
          total_items_affected: rows.map { |r| r[:item_id] }.uniq.size
        }
      end
    end
  end
end
