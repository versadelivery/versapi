module Commissions
  module Interactors
    class BuildPayout
      include Interactor
      include SentryCapturable

      delegate :group, :shop, :commissions_to_pay, :total_amount, to: :context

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
        target_group = group || shop&.group
        reseller_config = target_group&.shop_reseller_config
        CommissionPayout.create!(
          group: target_group,
          shop: shop || target_group&.primary_shop,
          total_amount: total_amount,
          status: :pending,
          pix_key: reseller_config&.pix_key,
          document: reseller_config&.document
        )
      end
    end
  end
end
