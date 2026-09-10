module Commissions
  class ReleaseAvailableJob < ApplicationJob
    queue_as :commissions

    def perform
      count = 0
      Commission.releasable.find_each do |commission|
        commission.release!
        count += 1
      end
      Rails.logger.info("[Commissions] #{count} comissões liberadas")
    end
  end
end
