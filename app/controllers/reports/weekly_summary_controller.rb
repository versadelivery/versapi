module Reports
  class WeeklySummaryController < ApplicationController
    def index
      result = Reports::Interactors::CalculateWeeklySummary.call(
        shop: current_shop
      )

      if result.success?
        render json: {
          current_week: result.current_week,
          previous_week: result.previous_week,
          comparison: result.comparison
        }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
