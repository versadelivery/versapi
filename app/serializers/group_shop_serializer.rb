class GroupShopSerializer < ApplicationSerializer
  set_type :group_shop

  attributes :id, :name, :slug, :status, :approved, :display_order, :address, :cellphone, :created_at

  attribute :blocked do |object|
    object.blocked?
  end

  attribute :block_reason do |object|
    object.blocked_reason
  end

  attribute :blocked_reason do |object|
    object.blocked_reason
  end

  attribute :pending_branch_approval do |object|
    object.pending_branch_approval?
  end

  attribute :is_open_now do |object|
    !object.is_closed?
  end

  attribute :needs_review do |object|
    object.needs_review?
  end
end
