module CatalogItems
  module Interactors
    # Tells which item of the shop already uses a barcode / scale code, so the form can warn before saving.
    class CheckCodes
      include Interactor

      delegate :shop, :barcode, :scale_code, :except_id, :shared_code, to: :context

      def call
        items = CatalogItem.joins(:catalog_group).where(catalog_groups: { shop_id: shop.id })
        items = items.where.not(id: except_id) if except_id.present?

        # compartilhando, só conflita com item que não marcou a caixinha
        items = items.where(shared_code: false) if ActiveModel::Type::Boolean.new.cast(shared_code)

        context.barcode_item = owner_name(items, :barcode, barcode.to_s.strip.presence)
        context.scale_code_item = owner_name(items, :scale_code, scale_code.to_s.strip.presence)
        context.taken_days = ActiveModel::Type::Boolean.new.cast(shared_code) ? taken_days : {}
      end

      private

      # Dias ocupados por outros itens que compartilham o código (calendário compartilhado)
      def taken_days
        siblings = CatalogItem.sharing_code(shop_id: shop.id, barcode: barcode.to_s.strip, scale_code: scale_code.to_s.strip, except_id: except_id.presence)
        siblings.each_with_object({}) do |sibling, taken|
          CatalogItem::WEEKDAY_COLUMNS.each { |col| taken[col] ||= sibling.name if sibling[col] }
        end
      end

      def owner_name(items, column, value)
        value && items.find_by(column => value)&.name
      end
    end
  end
end
