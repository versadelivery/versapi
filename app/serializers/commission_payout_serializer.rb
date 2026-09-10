class CommissionPayoutSerializer < ApplicationSerializer
  attributes :id, :total_amount, :status, :paid_at, :notes, :receipt_url, :pix_key, :document, :created_at

  attribute :commissions_count do |payout|
    payout.commissions.count
  end
end
