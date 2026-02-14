module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_actor

    def connect
      self.current_actor = find_verified_actor
    end

    private

    def find_verified_actor
      token = request.params[:token] || request.params["token"]
      if token.blank?
        reject_unauthorized_connection
      end

      result = Auth::Jwt::DecodeToken.call(token: token)
      unless result.success?
        reject_unauthorized_connection
      end

      decoded = result.decoded_token
      
      payload_hash = decoded.is_a?(Array) ? decoded[0] : decoded
      customer_id = payload_hash["customer_id"] || payload_hash[:customer_id]
      user_id = payload_hash["user_id"] || payload_hash[:user_id]

      actor = Customer.find_by(id: customer_id) || User.find_by(id: user_id)

      if actor.present?
        actor
      else
        reject_unauthorized_connection
      end
    end
  end
end
