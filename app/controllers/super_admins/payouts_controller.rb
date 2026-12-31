module SuperAdmins
  class PayoutsController < BaseController
    def create
      shop = Shop.find(params[:shop_id])

      result = Commissions::Organizers::CreatePayout.call(
        group: shop.group,
        shop: shop,
        commission_ids: params[:commission_ids]
      )

      if result.success?
        payout = result.commission_payout
        render json: CommissionPayoutSerializer.new(payout), status: :created
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end

    def update
      payout = CommissionPayout.find(params[:id])
      payout.mark_paid!(
        paid_at: params[:paid_at] || Time.current,
        notes: params[:notes],
        receipt_url: params[:receipt_url]
      )
      render json: CommissionPayoutSerializer.new(payout)
    end
  end
end
