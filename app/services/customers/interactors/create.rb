module Customers
  module Interactors
    class Create
      include Interactor

      delegate :params, to: :context

      def call
        context.customer = Customer.create(params)
      rescue => e
        context.fail!(error: e.message)
      end
    end
  end
end
