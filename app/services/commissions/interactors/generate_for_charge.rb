module Commissions
  module Interactors
    class GenerateForCharge
      include Interactor
      include SentryCapturable

      delegate :monthly_charge, to: :context

      def call
        return unless eligible?

        context.commission = create_commission
      rescue ActiveRecord::RecordNotUnique
        # Idempotência: comissão já existe para esta cobrança (corrida de webhook + sync)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def eligible?
        monthly_charge.paid? &&
          monthly_charge.charge_amount > 0 &&
          referred_shop.referred_by_shop.present? &&
          !referred_shop.commissions_blocked? &&
          # Indicador incluído depois do cadastro: só as mensalidades geradas a partir daí
          (referred_shop.referred_at.nil? || monthly_charge.created_at >= referred_shop.referred_at)
      end

      def referred_shop
        @referred_shop ||= monthly_charge.shop
      end

      def referrer_shop
        @referrer_shop ||= referred_shop.referred_by_shop
      end

      def rate
        12.0
      end

      def base_amount
        monthly_charge.charge_amount.to_f
      end

      def commission_amount
        (base_amount * rate / 100).round(2)
      end

      def available_at
        add_business_days(monthly_charge.paid_at.to_date, 15)
      end

      def add_business_days(start_date, days)
        date = start_date
        added = 0
        while added < days
          date += 1.day
          added += 1 unless date.saturday? || date.sunday?
        end
        date
      end

      def create_commission
        Commission.create!(
          referrer_shop: referrer_shop,
          referred_shop: referred_shop,
          monthly_charge: monthly_charge,
          reference_month: monthly_charge.reference_month,
          reference_year: monthly_charge.reference_year,
          base_amount: base_amount,
          rate: rate,
          amount: commission_amount,
          status: :pending,
          available_at: available_at
        )
      end
    end
  end
end
