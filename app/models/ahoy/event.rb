class Ahoy::Event < ApplicationRecord
  include Ahoy::QueryMethods

  self.table_name = "ahoy_events"

  belongs_to :visit
  belongs_to :user, optional: true

  before_create :attach_group_id_property

  private

  def attach_group_id_property
    return unless properties.is_a?(Hash)
    return if properties["group_id"].present? || properties[:group_id].present?

    shop_id = properties["shop_id"] || properties[:shop_id]
    return if shop_id.blank?

    group_id = Shop.where(id: shop_id).pick(:group_id)
    self.properties = properties.merge("group_id" => group_id) if group_id
  end
end
