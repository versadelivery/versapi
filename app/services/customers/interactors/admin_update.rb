module Customers
  module Interactors
    class AdminUpdate
      include Interactor
      include SentryCapturable

      delegate :customer_id, :params, :shop, to: :context

      def call
        customer = Customer.find(customer_id)

        attrs = {}
        attrs[:name] = params[:name] if params[:name].present?
        attrs[:email] = params[:email] if params[:email].present?
        attrs[:cellphone] = normalize_cellphone(params[:cellphone]) if params[:cellphone].present?

        customer.update!(attrs)
        context.customer = customer
        save_address(customer)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def normalize_cellphone(phone)
        phone.to_s.gsub(/\D/, "")
      end

      def save_address(customer)
        result = Customers::Interactors::SaveAddress.call(customer: customer, shop: shop, address: params[:address],
                                                          set_default: true)
        context.fail!(error: result.error) if result.failure?
      end
    end
  end
end
