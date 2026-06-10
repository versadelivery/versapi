module Auth
  module Jwt
    class DecodeToken
      include Interactor
      include SentryCapturable

      delegate :token, to: :context

      def call
        context.decoded_token = decode_token
      rescue JWT::ExpiredSignature
        context.fail!(error: "Token expirado")
      rescue JWT::DecodeError
        context.fail!(error: "Token inválido")
      end

      private

      def decode_token
        JWT.decode(token, ENV["JWT_SECRET"], true, { algorithm: "HS256" })
      end
    end
  end
end
