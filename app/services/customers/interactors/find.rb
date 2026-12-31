module Customers
  module Interactors
    class Find
      include Interactor
      include SentryCapturable

      delegate :params, :group, to: :context

      def call
        context.customer = find_customer
      rescue => e
        capture_and_fail!(e)
      end

      private

      def find_customer
        email = params[:email].to_s.strip.downcase
        return nil if email.blank?

        scope = Customer.where("LOWER(BTRIM(email)) = ?", email)
        scope = scope.where(group_id: group.id) if group.present?
        scope.first
      end
    end
  end
end
