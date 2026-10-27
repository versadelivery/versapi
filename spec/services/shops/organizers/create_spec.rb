require "rails_helper"

RSpec.describe Shops::Organizers::Create do
  let(:shop_params) do
    {
      name: "My Shop",
      cellphone: "(11) 99999-9999",
      address_street: "Rua Major Joaquim Alexandre",
      address_number: "120",
      address_neighborhood: "Centro",
      address_city: "Itapajé",
      address_state: "CE"
    }
  end

  let(:user_params) do
    {
      name: "John Doe",
      email: "john@example.com",
      password: "password123"
    }
  end

  let(:billing_config_params) do
    {
      document: "11.222.333/0001-81",
      billing_email: "billing@example.com"
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(shop_params: shop_params, user_params: user_params, billing_config_params: billing_config_params) }

    context "with the pin chosen on the map" do
      subject(:service) do
        described_class.call(
          shop_params: shop_params, user_params: user_params, billing_config_params: billing_config_params,
          shop_location: { latitude: "-3.6841324", longitude: "-39.5851265", address: "Rua X, 120" }
        )
      end

      it "stores it as the store location used by per-km delivery" do
        config = service.shop.shop_delivery_config
        expect([ config.latitude.to_f, config.longitude.to_f, config.location_address ]).to eq([ -3.6841324, -39.5851265, "Rua X, 120" ])
      end
    end

    context "with only one coordinate" do
      subject(:service) do
        described_class.call(
          shop_params: shop_params, user_params: user_params, billing_config_params: billing_config_params,
          shop_location: { latitude: "-3.68" }
        )
      end

      it "ignores the incomplete pin instead of saving half a location" do
        expect(service.success?).to be true
        expect(service.shop.shop_delivery_config.coordinates).to be_nil
      end
    end

    context "when all params are valid" do
      it "creates a shop with owner and returns token" do
        expect(service.success?).to be true
        expect(service.shop).to be_persisted
        expect(service.user).to be_persisted
        expect(service.token).to be_present

        # Verifica se o usuário é o owner da loja
        expect(service.user.shop).to eq(service.shop)
        expect(service.user.role).to eq("owner")

        # Verifica se o token contém as informações corretas
        decoded_token = JWT.decode(
          service.token,
          ENV["JWT_SECRET"],
          true,
          { algorithm: "HS256" }
        ).first

        expect(decoded_token["user_id"]).to eq(service.user.id)
      end
    end

    context "when the owner email is already registered" do
      let!(:existing_owner) { create(:user, email: "john@example.com") }

      it "rejects registration without moving the existing owner or leaving an orphan shop" do
        original_shop = existing_owner.shop
        expect { service }.not_to change(Shop, :count)
        expect(service).to be_failure
        expect(service.code).to eq("OWNER_EMAIL_TAKEN")
        expect(existing_owner.reload.shop).to eq(original_shop)
        expect(original_shop.users.where(role: :owner)).to include(existing_owner)
      end

      it "also rejects whitespace and capitalization variants" do
        user_params[:email] = " JOHN@EXAMPLE.COM "
        expect { service }.not_to change(Shop, :count)
        expect(service.code).to eq("OWNER_EMAIL_TAKEN")
      end
    end

    it "rolls back the shop if the database rejects a concurrent duplicate email" do
      allow(User).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)
      expect { service }.not_to change(Shop, :count)
      expect(service.code).to eq("OWNER_EMAIL_TAKEN")
    end

    context "when shop params are invalid" do
      let(:shop_params) { { name: "", cellphone: "" } }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when shop user params are invalid" do
      let(:user_params) { { name: "", email: "", password: "" } }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
