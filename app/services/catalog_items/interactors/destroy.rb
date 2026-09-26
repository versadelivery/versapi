module CatalogItems
  module Interactors
    class Destroy
      include Interactor
      include SentryCapturable

      delegate :catalog_item, to: :context

      def call
        catalog_item.destroy!
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
