module Reports
  module Interactors
    class CalculateItemModifications
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        audits = fetch_audits(parsed_start, parsed_end)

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

      def shop_order_ids
        @shop_order_ids ||= shop.orders.pluck(:id)
      end

      def fetch_audits(range_start, range_end)
        Audited::Audit
          .where(auditable_type: "OrderItem")
          .where(action: %w[update destroy])
          .where(created_at: range_start.beginning_of_day..range_end.end_of_day)
          .where(associated_type: "Order", associated_id: shop_order_ids)
          .includes(:user)
          .order(created_at: :desc)
      end

      def build_modifications(audits)
        audits.map do |audit|
          order_item = audit.auditable_type.constantize.unscoped.find_by(id: audit.auditable_id)

          {
            order_id: audit.associated_id,
            date_label: audit.created_at.strftime("%d/%m/%Y %H:%M"),
            item_name: order_item&.name || "Item removido",
            action: audit.action,
            changes: describe_changes(audit),
            user_name: audit.user&.name || "Sistema"
          }
        end
      end

      def describe_changes(audit)
        if audit.action == "destroy"
          "Item removido"
        else
          changes = audit.audited_changes
          changes.map do |field, values|
            label = field_label(field)
            "#{label}: #{values[0]} → #{values[1]}"
          end.join(", ")
        end
      end

      def field_label(field)
        {
          "quantity" => "Quantidade",
          "price" => "Preço",
          "total_price" => "Total",
          "name" => "Nome",
          "observation" => "Observação"
        }.fetch(field, field.humanize)
      end

      def build_summary(audits)
        updates = audits.count { |a| a.action == "update" }
        removals = audits.count { |a| a.action == "destroy" }
        orders_affected = audits.map(&:associated_id).uniq.count

        {
          total_modifications: audits.count,
          total_updates: updates,
          total_removals: removals,
          total_orders_affected: orders_affected
        }
      end
    end
  end
end
