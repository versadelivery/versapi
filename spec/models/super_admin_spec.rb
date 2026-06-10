require "rails_helper"

RSpec.describe SuperAdmin, type: :model do
  describe "validations" do
    subject { build(:super_admin) }

    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:email) }
    it { should validate_uniqueness_of(:email) }
    it { should validate_presence_of(:password).on(:create) }
    it { should validate_length_of(:password).is_at_least(6).on(:create) }
  end

  describe "email format validation" do
    it "rejects invalid emails" do
      admin = build(:super_admin, email: "not-an-email")
      expect(admin).not_to be_valid
    end

    it "accepts valid emails" do
      admin = build(:super_admin, email: "admin@example.com")
      expect(admin).to be_valid
    end
  end

  describe ".authenticate_with_token" do
    let(:super_admin) { create(:super_admin) }

    context "when token is nil" do
      it "returns nil" do
        expect(SuperAdmin.authenticate_with_token(nil)).to be_nil
      end
    end

    context "when token is invalid" do
      it "returns nil" do
        expect(SuperAdmin.authenticate_with_token("bad.token.here")).to be_nil
      end
    end

    context "when token is valid" do
      let(:token) do
        result = Auth::Jwt::EncodeToken.call(super_admin: super_admin)
        result.token
      end

      it "returns the super_admin" do
        expect(SuperAdmin.authenticate_with_token(token)).to eq(super_admin)
      end
    end
  end
end
