class TableSerializer < ApplicationSerializer
  attributes :number, :label, :capacity, :position_x, :position_y,
             :active, :shape, :created_at, :updated_at

  attribute :occupied do |object|
    object.occupied?
  end

  attribute :current_session do |object|
    session = object.current_session
    next nil unless session

    TableSessionSerializer.new(session).serializable_hash[:data]
  end
end
