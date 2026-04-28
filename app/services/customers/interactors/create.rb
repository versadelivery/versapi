module Customers
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        customer = Customer.new(params)

        if customer.save
          context.customer = customer
        else
          context.fail!(error: translate_errors(customer.errors))
        end
      rescue => e
        capture_and_fail!(e)
      end

      private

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
