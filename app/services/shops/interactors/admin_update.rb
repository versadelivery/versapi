module Shops
  module Interactors
    # Correção de dados pelo super admin: loja e dono na mesma transação. Nunca muda o link (slug).
    class AdminUpdate
      include Interactor
      include SentryCapturable

      EMAIL_TAKEN = "Este e-mail já está cadastrado em outra conta.".freeze
      INVALID_PHONE = "Telefone inválido. Use DDD e número.".freeze

      delegate :shop, :shop_params, :owner_params, to: :context

      def call
        shop.with_lock do
          update_shop(clean(shop_params))
          update_owner(clean(owner_params))
        end
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: message_for(e.record))
      rescue ActiveRecord::RecordNotUnique => e
        raise unless e.message.include?("index_users_on_normalized_email")

        context.fail!(error: EMAIL_TAKEN)
      end

      private

      def clean(params)
        params.to_h.symbolize_keys.transform_values { |value| value.to_s.strip }
      end

      def update_shop(attributes)
        return if attributes.empty?

        validate_cellphone(attributes[:cellphone]) if attributes.key?(:cellphone)
        attributes[:address_state] = attributes[:address_state].upcase if attributes.key?(:address_state)

        changed = Shop::ADDRESS_FIELDS.select { |field| attributes.key?(field) && attributes[field] != shop[field].to_s }
        Shop::ADDRESS_FIELDS.each { |field| attributes[field] = attributes[field].presence if attributes.key?(field) }
        # Loja antiga só tem o texto livre: `address` só é refeito quando um campo estruturado muda
        if changed.any?
          current = Shop::ADDRESS_FIELDS.index_with { |field| shop[field] }
          attributes[:address] = Shop.compose_address(current.merge(attributes.slice(*Shop::ADDRESS_FIELDS)))
        end

        shop.update!(attributes)
      end

      def update_owner(attributes)
        return if attributes.empty?

        owner = shop.main_owner
        context.fail!(error: "Esta loja não tem dono cadastrado.") unless owner
        validate_phone(attributes[:phone]) if attributes[:phone].present?

        # Link de redefinir senha enviado ao e-mail antigo deixa de valer
        if attributes.key?(:email) && !attributes[:email].casecmp?(owner.email.to_s.strip)
          attributes.merge!(reset_password_token: nil, reset_password_sent_at: nil)
        end

        owner.update!(attributes)
      end

      def validate_phone(value)
        digits = value.gsub(/\D/, "")
        context.fail!(error: INVALID_PHONE) unless digits.length.between?(10, 11)

        digits
      end

      # A máscara varia no banco: compara só os dígitos; filiais do mesmo grupo podem compartilhar o WhatsApp
      def validate_cellphone(value)
        digits = validate_phone(value)
        return unless Shop.where.not(group_id: shop.group_id).where("regexp_replace(cellphone, '\\D', '', 'g') = ?", digits).exists?

        context.fail!(error: "Este telefone já está cadastrado em outra loja.")
      end

      # O locale é `en`: nunca devolver full_messages
      def message_for(record)
        errors = record.errors
        # E-mail vazio vira nil e "já existe" nas contas sem e-mail: vazio e formato vêm primeiro
        return "E-mail inválido." if errors.of_kind?(:email, :blank) || errors.of_kind?(:email, :invalid)
        return EMAIL_TAKEN if errors.of_kind?(:email, :taken)
        return "E-mail inválido." if errors.include?(:email)
        return "Já existe uma loja com este nome." if record.is_a?(Shop) && errors.of_kind?(:name, :taken)
        return "Informe o nome." if errors.of_kind?(:name, :blank)
        return INVALID_PHONE if errors.include?(:phone) || errors.include?(:cellphone)
        return "Endereço inválido: confira o tamanho dos campos e a UF." if Shop::ADDRESS_FIELDS.any? { |field| errors.include?(field) }

        "Não foi possível salvar: confira os dados da loja."
      end
    end
  end
end
