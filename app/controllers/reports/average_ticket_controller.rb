module Reports
  class AverageTicketController < ApplicationController
    def index
      result = Reports::Interactors::CalculateAverageTicket.call(
        shop: current_shop,
        start_date: params[:start_date],
        end_date: params[:end_date],
        granularity: params[:granularity]
      )

      if result.success?
        render json: { summary: result.summary, breakdown: result.breakdown }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
