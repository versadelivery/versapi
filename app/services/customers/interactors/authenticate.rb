module Customers
  module Interactors
    class Authenticate
      include Interactor
      include SentryCapturable

      delegate :params, :customer, to: :context

      def call
        authenticate_customer
      rescue => e
        capture_and_fail!(e)
      end

      private

      def authenticate_customer
        raise "E-mail ou senha incorretos" if customer.blank?
        raise "Sua conta foi bloqueada" if customer.blocked?
        raise "E-mail ou senha incorretos" unless customer.authenticate(params[:password])
      end
    end
  end
end
