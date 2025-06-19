module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_actor

    def connect
      self.current_actor = find_verified_actor
    end

    private

    def find_verified_actor
      token = request.params[:token]
      result = Auth::Jwt::DecodeToken.call(token: token)
      if result.success?
        payload = result.decoded_token
      else
        reject_unauthorized_connection
      end

      actor = Customer.find_by(id: payload[0]["customer_id"]) || User.find_by(id: payload[0]["user_id"])

      if actor.present?
        actor
      else
        reject_unauthorized_connection
      end
    end
  end
end
