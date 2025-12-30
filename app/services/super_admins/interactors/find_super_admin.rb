module SuperAdmins
  module Interactors
    class FindSuperAdmin
      include Interactor

      delegate :params, to: :context

      def call
        context.super_admin = SuperAdmin.find_by(email: params[:email])
        context.fail!(error: "Super admin não encontrado") unless context.super_admin
      end
    end
  end
end
