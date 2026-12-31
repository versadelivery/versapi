class GroupMembership < ApplicationRecord
  belongs_to :user
  belongs_to :group, class_name: "ShopGroup"

  enum :role, { master: 0 }

  validates :role, presence: true
  validates :user_id, uniqueness: { scope: :group_id }
  validate :user_belongs_to_same_group

  private

  def user_belongs_to_same_group
    return if user.blank? || group.blank?
    return if user.group_id == group_id

    errors.add(:group_id, "deve ser o mesmo grupo do usuário")
  end
end
