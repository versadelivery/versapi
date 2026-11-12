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
        save_address
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      # Endereço opcional: vira o padrão do cliente nesta loja (mesmo caderno do PDV e do checkout)
      def save_address
        result = Customers::Interactors::SaveAddress.call(customer: context.customer, shop: shop,
                                                          address: params[:address], set_default: true)
        context.fail!(error: result.error) if result.failure?
      end
    end
  end
end
