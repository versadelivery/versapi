module Customers
  module Interactors
    class Find
      include Interactor

      delegate :params, to: :context

      def call
        context.customer = find_customer
      rescue => e
        context.fail!(error: e.message)
      end

      private

      def find_customer
        Customer.find_by(email: params[:email])
      end
    end
  end
end
