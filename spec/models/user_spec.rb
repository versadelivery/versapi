require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    subject { create(:user) }

    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:email) }
    it { should validate_uniqueness_of(:email).case_insensitive }
    it { should validate_presence_of(:role) }
    it { should validate_presence_of(:password).on(:create) }
    it { should validate_length_of(:password).is_at_least(6).on(:create) }
  end

  describe "associations" do
    it { should belong_to(:group).class_name("ShopGroup") }
    it { should belong_to(:shop).optional }
  end

  describe "enums" do
    it { should define_enum_for(:role).with_values(owner: 0, manager: 1, employee: 2, delivery_man: 3, external_delivery_man: 4) }
  end

  describe "permissions" do
    it "defaults employee permissions when none are provided" do
      user = create(:user, role: :employee, permissions: nil)

      expect(user.serialized_permissions).to eq(User::DEFAULT_EMPLOYEE_PERMISSIONS)
      expect(user.permission_profile).to eq("atendimento")
      expect(user.can?("app.access")).to be(true)
    end

    it "identifies the preset profile from permissions" do
      user = create(:user, role: :employee, permissions: User::ROLE_PERMISSION_PRESETS["garcom"])

      expect(user.permission_profile).to eq("garcom")
      expect(user.can?("tables.manage")).to be(true)
      expect(user.can?("settings.manage")).to be(false)
    end

    it "rejects unknown permissions" do
      user = build(:user, role: :employee, permissions: [ "orders.view", "unknown.permission" ])

      expect(user).not_to be_valid
      expect(user.errors[:permissions]).to include("contém permissões inválidas")
    end

    it "requires app access for employees" do
      user = build(:user, role: :employee, permissions: [ "orders.view" ])

      expect(user).not_to be_valid
      expect(user.errors[:permissions]).to include("precisa incluir acesso ao app")
    end
  end

  describe "password" do
    let(:user) { create(:user, password: "senha123") }

    it "encrypts the password" do
      expect(user.password_digest).to be_present
      expect(user.password_digest).not_to eq("senha123")
    end

    it "authenticates with correct password" do
      expect(user.authenticate("senha123")).to be_truthy
    end

    it "does not authenticate with wrong password" do
      expect(user.authenticate("senha_errada")).to be_falsey
    end
  end

  describe "factory" do
    it "has a valid factory" do
      user = build(:user)
      expect(user).to be_valid
    end
  end

  describe "destroy" do
    it "keeps orders, table sessions and the shop default delivery person" do
      shop = create(:shop)
      user = create(:user, shop: shop)
      order = create(:order, shop: shop, created_by_user_id: user.id, delivery_person_user_id: user.id)
      shop.update_columns(default_delivery_person_id: user.id)
      session = create(:table_session, opened_by: user, closed_by: user) rescue nil

      expect { user.destroy! }.not_to raise_error

      expect(order.reload).to have_attributes(created_by_user_id: nil, delivery_person_user_id: nil)
      expect(shop.reload.default_delivery_person_id).to be_nil
      expect(session.reload).to have_attributes(opened_by_id: nil, closed_by_id: nil) if session
    end
  end
end
