module Auth
  module Jwt
    class EncodeToken
      include Interactor

      delegate :user, :customer, to: :context

      def call
        raise "Usuário não encontrado" if user.blank? && customer.blank?
        context.token = generate_token
      rescue JWT::EncodeError
        context.fail!(error: "Erro ao gerar token")
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def generate_token
        JWT.encode(payload, ENV["JWT_SECRET"], "HS256")
      end

      def payload
        payload = {
          exp: 1.month.from_now.to_i
        }

        if user.present?
          payload[:user_id] = user.id
        elsif customer.present?
          payload[:customer_id] = customer.id
        end

        payload
      end
    end
  end
end
