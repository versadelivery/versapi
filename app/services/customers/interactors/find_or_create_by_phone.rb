module Customers
  module Interactors
    # Única porta de entrada para "achar ou criar o cliente pelo telefone" dentro de um grupo:
    # site, PDV e app usam a mesma lógica, então a mesma pessoa é sempre o mesmo cadastro no grupo.
    #
    # context in:  phone, name (opcional), shop (opcional), group (opcional), email (opcional)
    # context out: customer (nil quando não achou e não há dados para criar)
    class FindOrCreateByPhone
      include Interactor
      include SentryCapturable

      delegate :phone, :name, :shop, :group, :email, to: :context

      def call
        digits = phone.to_s.gsub(/\D/, "")
        return if digits.blank?

        target_group = resolve_group
        return unless target_group

        context.customer = find_existing(target_group, digits)

        if context.customer
          # cliente já existia só com o telefone: completa o que faltar sem sobrescrever o que já tem
          context.customer.update_column(:name, name) if name.present? && context.customer.name.blank?
          return
        end

        return if name.blank?

        context.customer = create_customer(target_group, digits)
      rescue ActiveRecord::RecordInvalid
        # criado ao mesmo tempo por outra requisição: busca de novo
        context.customer = find_existing(target_group, digits)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def resolve_group
        group || shop&.group || ShopGroup.order(:id).first
      end

      def find_existing(target_group, digits)
        scope = Customer.where(group_id: target_group.id)
        scope.find_by(cellphone: digits) || scope.find_by("LOWER(BTRIM(email)) = ?", temp_email(digits))
      end

      def create_customer(target_group, digits)
        Customer.create!(
          group: target_group,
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
