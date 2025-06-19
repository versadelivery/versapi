module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_customer

    def connect
      self.current_customer = find_verified_customer
    end

    private

    def find_verified_customer
      token = request.params[:token]
      result = Auth::Jwt::DecodeToken.call(token: token)
      if result.success?
        payload = result.decoded_token
      else
        reject_unauthorized_connection
      end

      customer = Customer.find_by(id: payload[0]["customer_id"])

      if customer.present?
        customer
      else
        reject_unauthorized_connection
      end
    end
  end
end
