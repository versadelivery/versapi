module CatalogItems
  module Interactors
    class Duplicate
      include Interactor
      include SentryCapturable

      delegate :catalog_item, to: :context

      def call
        ActiveRecord::Base.transaction do
          context.duplicated_item = duplicate_item
        end
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def duplicate_item
        new_item = catalog_item.dup
        new_item.name = generate_unique_name
        new_item.active = false
        # codes are unique per shop unless shared: the copy keeps them and both items become shared
        if catalog_item.barcode.present? || catalog_item.scale_code.present?
          catalog_item.update_columns(shared_code: true)
          new_item.shared_code = true
          # calendário compartilhado: a cópia nasce sem dias, o lojista escolhe os que o original liberar
          CatalogItem::WEEKDAY_COLUMNS.each { |col| new_item[col] = false }
        end

        # Clone image if it exists
        if catalog_item.image.attached?
          new_item.image.attach(catalog_item.image.blob)
        end

        if catalog_item.free_delivery_enabled? && catalog_item.free_delivery_selected_neighborhoods?
          neighborhood_ids = catalog_item.free_delivery_neighborhood_ids
          if neighborhood_ids.any?
            new_item.free_delivery_neighborhood_ids = neighborhood_ids
          else
            new_item.free_delivery_enabled = false
            new_item.free_delivery_scope = :all_areas
          end
        end

        new_item.save!

        # Duplicate associations
        duplicate_extras(new_item)
        duplicate_prepare_methods(new_item)
        duplicate_steps(new_item)
        duplicate_complement_groups(new_item)

        new_item
      end

      def duplicate_complement_groups(new_item)
        group_ids = catalog_item.catalog_complement_groups.where(shop_id: catalog_item.catalog_group.shop_id).pluck(:id)
        return if group_ids.empty?

        new_item.catalog_complement_group_ids = group_ids
      end

      def duplicate_extras(new_item)
        catalog_item.catalog_item_extras.each do |extra|
          new_item.catalog_item_extras.create!(extra.attributes.except("id", "catalog_item_id", "created_at", "updated_at"))
        end
      end

      def duplicate_prepare_methods(new_item)
        catalog_item.catalog_item_prepare_methods.each do |method|
          new_item.catalog_item_prepare_methods.create!(method.attributes.except("id", "catalog_item_id", "created_at", "updated_at"))
        end
      end

      def duplicate_steps(new_item)
        catalog_item.catalog_item_steps.each do |step|
          new_step = new_item.catalog_item_steps.create!(step.attributes.except("id", "catalog_item_id", "created_at", "updated_at"))
          step.catalog_item_step_options.each do |option|
            new_option = new_step.catalog_item_step_options.create!(option.attributes.except("id", "catalog_item_step_id", "created_at", "updated_at"))
            new_option.image.attach(option.image.blob) if option.image.attached?
          end
        end
      end

      def generate_unique_name
        base_name = catalog_item.name
        new_name = "#{base_name} (Cópia)"
        count = 1

        while CatalogItem.exists?(name: new_name, catalog_group_id: catalog_item.catalog_group_id)
          count += 1
          new_name = "#{base_name} (Cópia #{count})"
        end

        new_name
      end
    end
  end
end
