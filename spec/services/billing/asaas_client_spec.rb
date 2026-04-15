require "rails_helper"

RSpec.describe Billing::AsaasClient do
  let(:api_key) { "test_api_key" }
  let(:client) { described_class.new(api_key: api_key) }

  let(:mock_response) { instance_double(Faraday::Response) }
  let(:mock_connection) { instance_double(Faraday::Connection) }

  before do
    allow(Faraday).to receive(:new).and_return(mock_connection)
  end

  def stub_connection_method(http_method, response_status, response_body)
    allow(mock_connection).to receive(http_method).and_return(
      double("response", status: response_status, body: response_body)
    )
  end

  describe "#create_customer" do
    let(:params) { { name: "Test Shop", cpfCnpj: "12345678000195" } }

    context "when Asaas returns 201" do
      before do
        stub_connection_method(:post, 201, { id: "cus_abc123", name: "Test Shop" })
      end

      it "returns success with data" do
        result = client.create_customer(params)
        expect(result[:success]).to be true
        expect(result[:data][:id]).to eq("cus_abc123")
      end
    end

    context "when Asaas returns 400" do
      before do
        stub_connection_method(:post, 400, { errors: [ { description: "CPF inválido" } ] })
      end

      it "returns failure with error message" do
        result = client.create_customer(params)
        expect(result[:success]).to be false
        expect(result[:error]).to eq("CPF inválido")
      end
    end

    context "when Asaas returns 401" do
      before do
        stub_connection_method(:post, 401, {})
      end

      it "returns unauthorized error" do
        result = client.create_customer(params)
        expect(result[:success]).to be false
        expect(result[:error]).to include("Não autorizado")
      end
    end
  end

  describe "#find_customer" do
    context "when customer exists" do
      before do
        stub_connection_method(:get, 200, { id: "cus_abc123", name: "Test Shop" })
      end

      it "returns success with customer data" do
        result = client.find_customer("cus_abc123")
        expect(result[:success]).to be true
        expect(result[:data][:id]).to eq("cus_abc123")
      end
    end

    context "when customer not found" do
      before do
        stub_connection_method(:get, 404, {})
      end

      it "returns not found error" do
        result = client.find_customer("cus_notexist")
        expect(result[:success]).to be false
        expect(result[:error]).to include("não encontrado")
      end
    end
  end

  describe "#create_payment" do
    let(:params) do
      {
        customer: "cus_abc",
        billingType: "PIX",
        value: 79.0,
        dueDate: "2026-04-07"
      }
    end

    context "when payment is created successfully" do
      before do
        stub_connection_method(:post, 201, { id: "pay_xyz789", invoiceUrl: "https://asaas.com/i/123" })
      end

      it "returns success with payment data" do
        result = client.create_payment(params)
        expect(result[:success]).to be true
        expect(result[:data][:id]).to eq("pay_xyz789")
      end
    end

    context "when payment creation fails" do
      before do
        stub_connection_method(:post, 422, { errors: [ { description: "Customer not found" } ] })
      end

      it "returns failure" do
        result = client.create_payment(params)
        expect(result[:success]).to be false
        expect(result[:error]).to eq("Customer not found")
      end
    end
  end

  describe "#get_payment" do
    context "when payment exists" do
      before do
        stub_connection_method(:get, 200, { id: "pay_xyz", status: "RECEIVED" })
      end

      it "returns success with payment data" do
        result = client.get_payment("pay_xyz")
        expect(result[:success]).to be true
        expect(result[:data][:status]).to eq("RECEIVED")
      end
    end
  end

  describe "#cancel_payment" do
    context "when cancellation succeeds" do
      before do
        stub_connection_method(:delete, 200, { id: "pay_xyz", status: "DELETED" })
      end

      it "returns success" do
        result = client.cancel_payment("pay_xyz")
        expect(result[:success]).to be true
      end
    end
  end

  describe "#get_pix_qr_code" do
    context "when pix qr code exists" do
      before do
        stub_connection_method(:get, 200, { payload: "00020126", encodedImage: "base64data" })
      end

      it "returns success with pix data" do
        result = client.get_pix_qr_code("pay_xyz")
        expect(result[:success]).to be true
        expect(result[:data][:payload]).to eq("00020126")
      end
    end

    context "when pix qr code not found" do
      before do
        stub_connection_method(:get, 404, {})
      end

      it "returns failure" do
        result = client.get_pix_qr_code("pay_xyz")
        expect(result[:success]).to be false
      end
    end
  end

  describe "handle_response for unexpected status" do
    before do
      stub_connection_method(:get, 500, {})
    end

    it "returns error for unexpected status codes" do
      result = client.get_payment("pay_xyz")
      expect(result[:success]).to be false
      expect(result[:error]).to include("500")
    end
  end
end
