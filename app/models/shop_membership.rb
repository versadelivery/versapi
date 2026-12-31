class ShopMembership < ApplicationRecord
  belongs_to :user
  belongs_to :shop

  enum :role, {
    manager: 1,
    employee: 2,
    delivery_man: 3,
    external_delivery_man: 4
  }

  validates :role, presence: true
  validates :user_id, uniqueness: { scope: :shop_id }
  validate :user_and_shop_in_same_group
  validate :manager_restricted_to_single_shop
  validate :permissions_must_be_known

  before_validation :normalize_permissions

  def effective_permissions
    return User::MANAGER_PERMISSION_KEYS if manager?
    return User::DEFAULT_EMPLOYEE_PERMISSIONS if employee? && permissions.nil?
    return [] if delivery_man? || external_delivery_man?

    Array(permissions).map(&:to_s)
  end

  private

  def normalize_permissions
    return if permissions.nil?

    self.permissions = Array(permissions).map(&:to_s).reject(&:blank?).uniq
  end

  def permissions_must_be_known
    return if permissions.nil?

    invalid_permissions = Array(permissions).map(&:to_s) - User::PERMISSION_KEYS
    return if invalid_permissions.empty?

    errors.add(:permissions, "contém permissões inválidas")
  end

  def user_and_shop_in_same_group
    return if user.blank? || shop.blank?
    return if user.group_id == shop.group_id

    errors.add(:shop_id, "deve pertencer ao mesmo grupo do usuário")
  end

  def manager_restricted_to_single_shop
    return unless user_id.present?
    return unless manager? || user&.shop_memberships&.manager&.where&.not(id: id)&.exists?

    if ShopMembership.where(user_id: user_id).where.not(id: id).exists?
      errors.add(:base, "Gerente só pode estar vinculado a uma única loja")
    end
  end
end
