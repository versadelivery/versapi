module Reports
  class StatementController < ApplicationController
    def index
      result = Reports::Interactors::CalculateStatement.call(
        shop: current_shop,
        date: params[:date],
        start_date: params[:start_date],
        end_date: params[:end_date],
        start_time: params[:start_time],
        end_time: params[:end_time],
        payment_method: params[:payment_method]
      )

      if result.success?
        render json: { items: result.items, summary: result.summary, period: result.period, payment_methods: result.payment_methods, payment_groups: result.payment_groups }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
