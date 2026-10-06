class AddWeekdayAvailabilityToCatalogCategories < ActiveRecord::Migration[8.0]
  DAYS = %i[sunday monday tuesday wednesday thursday friday saturday].freeze

  def change
    DAYS.each do |day|
      add_column :catalog_categories, :"#{day}_active", :boolean, default: true, null: false
    end
  end
end
