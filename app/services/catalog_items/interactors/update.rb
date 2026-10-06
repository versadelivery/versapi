module CatalogItems
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :catalog_item, :params, to: :context

      def call
        context.catalog_item = update_catalog_item
      rescue ActiveRecord::RecordInvalid => e
        failure = CatalogItems::ErrorMessages.from_record(e.record)
        Sentry.capture_exception(e)
        context.fail!(error: failure[:message].presence || e.message, fields: failure[:fields])
      rescue ActiveRecord::RecordNotFound => e
        capture_and_fail!(e, message: CatalogItems::ErrorMessages::RELOAD_MESSAGE)
      rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::InvalidForeignKey => e
        capture_and_fail!(e, message: CatalogItems::ErrorMessages::IN_USE_MESSAGE)
      end

      private

      def update_catalog_item
        catalog_item.update!(params)
        catalog_item.reload
      end
    end
  end
end
