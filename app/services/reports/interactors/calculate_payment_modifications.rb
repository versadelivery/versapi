module Reports
  module Interactors
    class CalculatePaymentModifications
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      PAYMENT_LABELS = {
        "cash" => "Dinheiro",
        "debit" => "Débito",
        "credit" => "Crédito",
        "manual_pix" => "Pix",
        "asaas_pix" => "PIX Automático",
        "store_credit" => "Fiado/Crediário",
        "food_voucher" => "Vale alimentação / refeição"
      }.freeze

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
          .where(auditable_type: "Order", auditable_id: shop_order_ids)
          .where(action: "update")
          .where(created_at: range_start.beginning_of_day..range_end.end_of_day)
          .where("audited_changes ? 'payment_method'")
          .includes(:user)
          .order(created_at: :desc)
      end

      def build_modifications(audits)
        audits.map do |audit|
          changes = audit.audited_changes["payment_method"]
          old_val = changes[0]
          new_val = changes[1]

          {
            order_id: audit.auditable_id,
            date_label: audit.created_at.strftime("%d/%m/%Y %H:%M"),
            old_payment_method: payment_label(old_val),
            new_payment_method: payment_label(new_val),
            user_name: audit.user&.name || "Sistema"
          }
        end
      end

      def payment_label(value)
        PAYMENT_LABELS.fetch(value.to_s, value.to_s)
      end

      def build_summary(audits)
        orders_affected = audits.map(&:auditable_id).uniq.count

        {
          total_modifications: audits.count,
          total_orders_affected: orders_affected
        }
      end
    end
  end
end
