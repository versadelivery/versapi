module Customers
  module Interactors
    class AdminUpdate
      include Interactor
      include SentryCapturable

      delegate :customer_id, :params, to: :context

      def call
        customer = Customer.find(customer_id)

        attrs = {}
        attrs[:name] = params[:name] if params[:name].present?
        attrs[:email] = params[:email] if params[:email].present?
        attrs[:cellphone] = normalize_cellphone(params[:cellphone]) if params[:cellphone].present?

        customer.update!(attrs)
        context.customer = customer
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def normalize_cellphone(phone)
        phone.to_s.gsub(/\D/, "")
      end
    end
  end
end
