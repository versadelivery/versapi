module SuperAdmins
  module Interactors
    class AuthenticateSuperAdmin
      include Interactor
      include SentryCapturable

      delegate :super_admin, :params, to: :context

      def call
        raise "Super admin não encontrado" if super_admin.blank?
        raise "Senha inválida" unless authenticate_super_admin
        context.super_admin = super_admin
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def authenticate_super_admin
        @authenticate ||= super_admin.authenticate(params[:password])
      end
    end
  end
end
