module Billing
  class SyncPaymentStatusJob < ApplicationJob
    queue_as :billing

    def perform
      count = 0
      MonthlyCharge.unpaid.where.not(asaas_payment_id: nil).find_each do |charge|
        Billing::Interactors::SyncAsaasPayment.call(monthly_charge: charge)
        count += 1
      end
      Rails.logger.info("[Billing] #{count} pagamentos sincronizados com Asaas")
    end
  end
end
