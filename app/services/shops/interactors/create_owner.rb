module Shops
  module Interactors
    class CreateOwner
      include Interactor
      include SentryCapturable

      delegate :shop, :user_params, to: :context

      def call
        context.user = create_shop_user
      rescue ActiveRecord::RecordInvalid => e
        if e.record.errors.of_kind?(:email, :taken)
          email_taken!
        else
          context.fail!(error: e.record.errors.full_messages.join(", "))
        end
      rescue ActiveRecord::RecordNotUnique
        email_taken!
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def email_taken!
        context.fail!(
          error: "Este e-mail já está cadastrado. Entre na conta existente ou use outro e-mail para a nova loja.",
          code: "OWNER_EMAIL_TAKEN",
          field: "shop_user.email"
        )
      end

      def create_shop_user
        User.create!(user_params.merge(group: shop.group, shop: shop, role: :owner))
      end
    end
  end
end
