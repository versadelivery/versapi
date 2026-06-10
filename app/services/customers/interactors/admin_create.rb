module Customers
  module Interactors
    class AdminCreate
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.customer = Customer.create!(
          name: params[:name],
          email: params[:email],
          cellphone: normalize_cellphone(params[:cellphone]),
          password: SecureRandom.hex(8),
          created_by_shop: shop
        )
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
