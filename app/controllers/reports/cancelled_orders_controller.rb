module Reports
  class CancelledOrdersController < ApplicationController
    def index
      result = Reports::Interactors::CalculateCancelledOrders.call(
        shop: current_shop,
        start_date: params[:start_date],
        end_date: params[:end_date]
      )

      if result.success?
        render json: { cancellations: result.cancellations, summary: result.summary }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
