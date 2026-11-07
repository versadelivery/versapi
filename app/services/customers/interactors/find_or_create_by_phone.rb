module Customers
  module Interactors
    # Única porta de entrada para "achar ou criar o cliente pelo telefone": site, PDV e app usam a mesma
    # lógica, então a mesma pessoa é sempre o mesmo cadastro (mesma tabela, mesmo telefone em só dígitos).
    #
    # context in:  phone, name (opcional), shop (opcional: loja que cadastrou), email (opcional)
    # context out: customer (nil quando não achou e não há dados para criar)
    class FindOrCreateByPhone
      include Interactor
      include SentryCapturable

      delegate :phone, :name, :shop, :email, to: :context

      def call
        digits = phone.to_s.gsub(/\D/, "")
        return if digits.blank?

        context.customer = find_existing(digits)

        if context.customer
          # cliente já existia só com o telefone: completa o que faltar sem sobrescrever o que já tem
          context.customer.update_column(:name, name) if name.present? && context.customer.name.blank?
          return
        end

        return if name.blank?

        context.customer = create_customer(digits)
      rescue ActiveRecord::RecordInvalid
        # criado ao mesmo tempo por outra requisição: busca de novo
        context.customer = find_existing(digits)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def find_existing(digits)
        Customer.find_by(cellphone: digits) || Customer.find_by(email: temp_email(digits))
      end

      def create_customer(digits)
        Customer.create!(
          name: name.strip,
          cellphone: digits,
          email: email.presence || temp_email(digits),
          password: SecureRandom.hex(16),
          created_by_shop: shop
        )
      end

      def temp_email(digits)
        "#{digits}#{Customer::TEMP_EMAIL_SUFFIX}"
      end
    end
  end
end
