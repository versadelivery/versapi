module Reports
  class SalesByPeriodController < ApplicationController
    def index
      result = Reports::Interactors::CalculateSalesByPeriod.call(
        shop: current_shop,
        start_date: params[:start_date],
        end_date: params[:end_date]
      )

      if result.success?
        render json: { data: result.data }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
