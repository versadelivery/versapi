module Reports
  class StatementController < ApplicationController
    def index
      result = Reports::Interactors::CalculateStatement.call(
        shop: current_shop,
        date: params[:date],
        start_time: params[:start_time],
        end_time: params[:end_time]
      )

      if result.success?
        render json: { items: result.items, summary: result.summary, period: result.period }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
