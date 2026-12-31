module SuperAdmins
  class CommissionsController < BaseController
    def index
      commissions = Commission.includes(:referrer_group, :referred_group, :referrer_shop, :referred_shop, :monthly_charge)
                              .order(created_at: :desc)

      commissions = commissions.where(status: params[:status]) if params[:status].present?
      commissions = commissions.where(referrer_group_id: params[:group_id]) if params[:group_id].present?

      if params[:shop_id].present?
        shop = Shop.find_by(id: params[:shop_id])
        commissions = shop ? commissions.where(referrer_group_id: shop.group_id) : commissions.none
      end

      if params[:year].present? && params[:month].present?
        commissions = commissions.for_period(params[:year].to_i, params[:month].to_i)
      end

      render json: CommissionSerializer.new(commissions)
    end

    def release
      commission = Commission.find(params[:id])
      return render json: { error: "Comissão não está em carência" }, status: :unprocessable_entity unless commission.pending?

      commission.update!(status: :available, available_at: Time.current)
      render json: CommissionSerializer.new(commission)
    end

    def summary
      render json: {
        pending_count: Commission.pending.count,
        pending_amount: Commission.pending.sum(:amount).to_f,
        available_count: Commission.available.count,
        available_amount: Commission.available.sum(:amount).to_f,
        paid_count: Commission.paid.count,
        paid_amount: Commission.paid.sum(:amount).to_f,
        suspended_count: Commission.suspended.count
      }
    end
  end
end
