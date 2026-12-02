module CatalogComplementGroups
  module Interactors
    # Copia a lista de adicionais com todas as opções (mesma ordem e preços); a cópia não herda os vínculos com itens.
    class Duplicate
      include Interactor
      include SentryCapturable

      MAX_NAME_LENGTH = 255

      delegate :group, to: :context

      def call
        ActiveRecord::Base.transaction do
          copy = group.shop.catalog_complement_groups.create!(name: unique_name)
          group.catalog_complement_options.each_with_index do |option, index|
            option_name = option.name.to_s.strip
            next if option_name.blank?

            copy.catalog_complement_options.create!(
              name: option_name,
              price: normalized_price(option.price),
              position: option.position.to_i.positive? ? option.position.to_i : index + 1
            )
          end
          context.duplicated_group = copy
        end
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def normalized_price(raw_price)
        return 0 if raw_price.nil?

        price = raw_price.to_d
        price.negative? ? 0 : price
      end

      def unique_name
        names = group.shop.catalog_complement_groups.pluck(:name)
        base = group.name.to_s.strip
        name = build_copy_name(base, " (Cópia)")
        count = 1
        name = build_copy_name(base, " (Cópia #{count += 1})") while names.include?(name)
        name
      end

      def build_copy_name(base, suffix)
        max_base = [ MAX_NAME_LENGTH - suffix.length, 1 ].max
        "#{base.slice(0, max_base).rstrip}#{suffix}"
      end
    end
  end
end
