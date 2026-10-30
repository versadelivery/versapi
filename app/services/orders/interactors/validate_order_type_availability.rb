module Orders
  module Interactors
    # O lojista pode desligar entrega ou retirada para os pedidos feitos pelo cliente.
    # Pedidos lançados pela equipe (PDV, mesas) e pedidos de mesa não passam por esta regra.
    class ValidateOrderTypeAvailability
      include Interactor
      include SentryCapturable

      delegate :shop, :params, :created_by_user_id, to: :context

      def call
        return if created_by_user_id.present? || params[:table_session_id].present?
        return if config.blank?

        if withdrawal?
          context.fail!(error: "Esta loja não está aceitando retirada no momento.") unless config.accepts_pickup?
        elsif !config.accepts_delivery?
          context.fail!(error: "Esta loja não está aceitando entrega no momento.")
        end
      end

      private

      def config
        @config ||= shop&.shop_delivery_config
      end

      def withdrawal?
        ActiveModel::Type::Boolean.new.cast(params[:withdrawal]) || false
      end
    end
  end
end
