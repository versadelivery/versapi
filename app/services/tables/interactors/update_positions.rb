module Tables
  module Interactors
    class UpdatePositions
      include Interactor

      delegate :shop, :positions, to: :context

      def call
        ActiveRecord::Base.transaction do
          positions.each do |position|
            table = shop.tables.find(position[:id])
            table.update!(position_x: position[:position_x], position_y: position[:position_y])
          end
        end
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
