module Reports
  class MonthlyRevenueController < ApplicationController
    def index
      result = Reports::Interactors::CalculateMonthlyRevenue.call(
        shop: current_shop,
        months: params[:months]&.to_i
      )

      if result.success?
        render json: { data: result.data, summary: result.summary }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
