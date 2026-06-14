module Auth
  module Jwt
    class EncodeToken
      include Interactor
      include SentryCapturable

      delegate :user, :customer, :super_admin, :impersonated_by_super_admin_id, to: :context

      def call
        raise "Usuário não encontrado" if user.blank? && customer.blank? && super_admin.blank?
        context.token = generate_token
      rescue JWT::EncodeError
        context.fail!(error: "Erro ao gerar token")
      rescue StandardError => e
        capture_and_fail!(e)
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
          payload[:impersonated_by_super_admin_id] = impersonated_by_super_admin_id if impersonated_by_super_admin_id.present?
        elsif customer.present?
          payload[:customer_id] = customer.id
        elsif super_admin.present?
          payload[:super_admin_id] = super_admin.id
        end

        payload
      end
    end
  end
end
