module Customers
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        customer = claimable_customer || Customer.new(params)
        customer.assign_attributes(claim_attributes) if customer.persisted?

        if customer.save
          context.customer = customer
        else
          context.fail!(error: translate_errors(customer.errors))
        end
      rescue => e
        capture_and_fail!(e)
      end

      private

      # O telefone já tem cadastro criado só pelo número (pedido do site sem conta ou do PDV): a conta nova
      # completa esse mesmo cadastro, em vez de criar um segundo (ou recusar por "celular já em uso").
      def claimable_customer
        digits = params[:cellphone].to_s.gsub(/\D/, "")
        existing = Customer.find_by(cellphone: digits) if digits.present?
        existing if existing&.temp_email?
      end

      def claim_attributes
        { email: params[:email], password: params[:password], name: params[:name].presence }.compact
      end

      def translate_errors(errors)
        error_messages = {
          "Email has already been taken" => "Este email já está em uso",
          "Cellphone has already been taken" => "Este celular já está em uso",
          "Email is invalid" => "Email inválido",
          "Password is too short (minimum is 6 characters)" => "Senha deve ter no mínimo 6 caracteres",
          "Name can't be blank" => "Nome é obrigatório",
          "Email can't be blank" => "Email é obrigatório",
          "Password can't be blank" => "Senha é obrigatória",
          "Cellphone can't be blank" => "Celular é obrigatório",
          "Cellphone is too short (minimum is 10 characters)" => "Celular deve ter no mínimo 10 dígitos"
        }

        translated_errors = errors.full_messages.map do |message|
          error_messages[message] || message
        end

        translated_errors.join(", ")
      end
    end
  end
end
