module CatalogComplementGroups
  module Interactors
    # Copia a lista de adicionais com todas as opções (mesma ordem e preços); a cópia não herda os vínculos com itens.
    class Duplicate
      include Interactor
      include SentryCapturable

      delegate :group, to: :context

      def call
        ActiveRecord::Base.transaction do
          copy = group.shop.catalog_complement_groups.create!(name: unique_name)
          group.catalog_complement_options.each do |option|
            copy.catalog_complement_options.create!(option.attributes.slice("name", "price", "position"))
          end
          context.duplicated_group = copy
        end
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def unique_name
        names = group.shop.catalog_complement_groups.pluck(:name)
        name = "#{group.name} (Cópia)"
        count = 1
        name = "#{group.name} (Cópia #{count += 1})" while names.include?(name)
        name
      end
    end
  end
end
