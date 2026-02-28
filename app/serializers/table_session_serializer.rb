class TableSessionSerializer < ApplicationSerializer
  attributes :opened_at, :closed_at, :status, :customer_name,
             :customer_count, :notes, :total_amount, :created_at, :updated_at

  attribute :duration_minutes do |object|
    object.duration_minutes
  end

  attribute :table_number do |object|
    object.table.number
  end

  attribute :table_label do |object|
    object.table.label
  end

  attribute :opened_by_name do |object|
    object.opened_by.name
  end

  attribute :closed_by_name do |object|
    object.closed_by&.name
  end
end
