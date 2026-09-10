module ShopWorkingSchedules
  module Interactors
    class Destroy
      include Interactor

      delegate :id, :shop, to: :context

      def call
        schedule = shop.shop_working_schedules.find(id)
        schedule.destroy!
      rescue ActiveRecord::RecordNotFound
        context.fail!(error: "Horário não encontrado")
      end
    end
  end
end
