module Orders
  module Interactors
    # Pedido agendado: confere se a loja aceita agendar este tipo de pedido e se o horário é um dos oferecidos
    # (Scheduling::Slots). Pedido normal passa direto.
    class ValidateScheduling
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        return if params[:scheduled_for].blank?

        withdrawal = ActiveModel::Type::Boolean.new.cast(params[:withdrawal]) || false
        context.fail!(error: "Esta loja não aceita pedidos agendados") unless shop.scheduling_allows?(withdrawal)
        context.fail!(error: "Pedidos de mesa não podem ser agendados") if params[:table_session_id].present?
        # O Pix online é cobrado na criação, pelo preço de hoje; o preço do agendado é refeito na liberação
        context.fail!(error: "Pix online não está disponível em pedidos agendados") if params[:payment_method].to_s == "asaas_pix"

        time = parse_time(params[:scheduled_for])
        context.fail!(error: "Horário de agendamento inválido") unless time
        context.fail!(error: "Esse horário não está mais disponível. Escolha outro horário.") unless Scheduling::Slots.valid?(shop, time)

        context.scheduled_for = time
      rescue Interactor::Failure
        raise
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def parse_time(value)
        Time.zone.parse(value.to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end
