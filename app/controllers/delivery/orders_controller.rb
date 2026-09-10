module Delivery
  class OrdersController < BaseController
    def index
      result = Delivery::Interactors::ListOrders.call(delivery_person: current_delivery_person)
      render json: DeliveryOrderSerializer.new(result.orders)
    end

    def update
      result = Delivery::Interactors::UpdateStatus.call(
        delivery_person: current_delivery_person,
        order_id: params[:id],
        status: params.dig(:order, :status),
        cancellation_reason: params.dig(:order, :cancellation_reason),
        cancellation_reason_type: params.dig(:order, :cancellation_reason_type)
      )

      if result.success?
        render json: DeliveryOrderSerializer.new(result.order)
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
