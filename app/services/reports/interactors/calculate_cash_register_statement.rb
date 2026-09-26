module Reports
  module Interactors
    class CalculateCashRegisterStatement
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      ENTRY_KINDS = %w[opening manual_entry order_pix order_credit order_debit order_cash order_store_credit order_food_voucher].freeze
      EXIT_KINDS = %w[order_canceled draw_pix draw_cash].freeze

      KIND_LABELS = {
        "opening" => "Abertura",
        "manual_entry" => "Entrada Manual",
        "order_pix" => "Pedido (Pix)",
        "order_credit" => "Pedido (Crédito)",
        "order_debit" => "Pedido (Débito)",
        "order_cash" => "Pedido (Dinheiro)",
        "order_store_credit" => "Pedido (Fiado/Crediário)",
        "order_food_voucher" => "Pedido (Vale alimentação / refeição)",
        "order_canceled" => "Pedido Cancelado",
        "draw_pix" => "Sangria (Pix)",
        "draw_cash" => "Sangria (Dinheiro)"
      }.freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        transactions = fetch_transactions(parsed_start, parsed_end)

        context.transactions = build_transactions(transactions)
        context.summary = build_summary(context.transactions)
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

      def fetch_transactions(range_start, range_end)
        cash_register_ids = shop.cash_registers.pluck(:id)

        CashRegisterTransaction
          .where(cash_register_id: cash_register_ids)
          .where(created_at: range_start.beginning_of_day..range_end.end_of_day)
          .order(created_at: :desc)
      end

      def build_transactions(transactions)
        transactions.map do |t|
          kind = t.kind
          {
            id: t.id,
            date_label: t.created_at.strftime("%d/%m/%Y %H:%M"),
            kind: kind,
            kind_label: KIND_LABELS[kind] || kind,
            type: ENTRY_KINDS.include?(kind) ? "entry" : "exit",
            description: t.description,
            amount: t.amount.to_f.round(2)
          }
        end
      end

      def build_summary(transactions)
        entries = transactions.select { |t| t[:type] == "entry" }
        exits = transactions.select { |t| t[:type] == "exit" }

        total_entries = entries.sum { |t| t[:amount] }
        total_exits = exits.sum { |t| t[:amount] }

        {
          total_entries: total_entries.round(2),
          total_exits: total_exits.round(2),
          balance: (total_entries - total_exits).round(2),
          transaction_count: transactions.size
        }
      end
    end
  end
end
