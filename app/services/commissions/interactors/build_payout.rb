module Commissions
  module Interactors
    class BuildPayout
      include Interactor
      include SentryCapturable

      delegate :shop, :commissions_to_pay, :total_amount, to: :context

      def call
        payout = create_payout
        Commission.where(id: commissions_to_pay.map(&:id))
                  .update_all(status: Commission.statuses[:paid], commission_payout_id: payout.id)
        context.commission_payout = payout
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def create_payout
        reseller_config = shop.shop_reseller_config
        CommissionPayout.create!(
          shop: shop,
          total_amount: total_amount,
          status: :pending,
          pix_key: reseller_config&.pix_key,
          document: reseller_config&.document
        )
      end
    end
  end
end
