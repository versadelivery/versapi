module Customers
  module Interactors
    class AdminCreate
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        # Clientes são contas globais: telefone que já tem cadastro (do site, do PDV ou de outra loja) é reaproveitado
        found = Customers::Interactors::FindOrCreateByPhone.call(
          phone: params[:cellphone], name: params[:name], email: params[:email], shop: shop
        )
        context.customer = found.customer || Customer.create!(
          name: params[:name],
          email: params[:email],
          cellphone: params[:cellphone],
          password: SecureRandom.hex(8),
          created_by_shop: shop
        )
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
