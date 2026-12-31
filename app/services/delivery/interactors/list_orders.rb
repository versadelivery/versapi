module Delivery
  module Interactors
    class ListOrders
      include Interactor
      include SentryCapturable

      delegate :delivery_person, to: :context

      PENDING_STATUSES = %w[ready left_for_delivery].freeze
      DELIVERED_STATUS = "delivered"

      def call
        pending = Order
          .where(delivery_person_user_id: delivery_person.id)
          .where(status: PENDING_STATUSES)

        delivered = Order
          .where(delivery_person_user_id: delivery_person.id)
          .where(status: DELIVERED_STATUS)
          .from_today

        context.orders = Order
          .where(id: pending.select(:id).or(delivered.select(:id)))
          .includes(:shop, :order_address, :order_items, :customer)
          .order(created_at: :asc)
      end
    end
  end
end
