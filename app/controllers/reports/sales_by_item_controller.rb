module Reports
  class SalesByItemController < ApplicationController
    def index
      result = Reports::Interactors::CalculateSalesByItem.call(
        shop: current_shop,
        start_date: params[:start_date],
        end_date: params[:end_date]
      )

      if result.success?
        render json: { items: result.items, groups: result.groups, sub_items: result.sub_items }
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
