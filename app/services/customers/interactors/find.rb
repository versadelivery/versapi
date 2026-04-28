module Customers
  module Interactors
    class Find
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        context.customer = find_customer
      rescue => e
        capture_and_fail!(e)
      end

      private

      def find_customer
        Customer.find_by(email: params[:email])
      end
    end
  end
end
