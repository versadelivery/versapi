module Auth
  module Jwt
    class EncodeToken
      include Interactor

      delegate :user, to: :context

      def call
        raise "Usuário não encontrado" if user.blank?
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
        {
          user_id: user.id,
          shop_id: user.shop_id,
          role: user.role,
          exp: 1.month.from_now.to_i
        }
      end
    end
  end
end
