module Customers
  module Interactors
    class AdminCreate
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        phone = normalize_cellphone(params[:cellphone])

        # Clientes são contas globais: se o telefone já tem conta, a loja reaproveita em vez de duplicar
        existing = Customer.find_by(cellphone: phone) if phone.present?
        return context.customer = existing if existing

        context.customer = Customer.create!(
          name: params[:name],
          email: params[:email].presence || temp_email(phone),
          cellphone: phone,
          password: SecureRandom.hex(8),
          created_by_shop: shop
        )
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def normalize_cellphone(phone)
        phone.to_s.gsub(/\D/, "")
      end

      # mesmo padrão do cadastro automático de pedidos do PDV (OrdersController)
      def temp_email(phone)
        phone.present? ? "#{phone}@temp.com" : nil
      end
    end
  end
end
