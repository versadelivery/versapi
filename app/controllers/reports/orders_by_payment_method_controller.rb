module Reports
  class OrdersByPaymentMethodController < ApplicationController
    def index
      result = Reports::Interactors::CalculateOrdersByPaymentMethod.call(
        shop: current_shop,
        date: params[:date]
      )

      if result.success?
        render json: { data: result.data, summary: result.summary }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
