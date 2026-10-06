module CatalogItems
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        context.catalog_item = create_catalog_item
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

      def create_catalog_item
        CatalogItem.create!(params)
      end
    end
  end
end
