require "rails_helper"

RSpec.describe ShopOrderFlowConfig, "#valid_transition? para retirada" do
  let(:without_ready) { described_class.new(statuses: %w[received accepted in_preparation left_for_delivery delivered]) }

  it "retirada pula 'saiu para entrega' mesmo quando a loja não usa 'pronto'" do
    expect(without_ready.valid_transition?("in_preparation", "delivered", withdrawal: true)).to be true
  end

  it "entrega continua passando por 'saiu para entrega'" do
    expect(without_ready.valid_transition?("in_preparation", "delivered")).to be false
    expect(without_ready.valid_transition?("in_preparation", "left_for_delivery")).to be true
  end

  it "não deixa pular etapas" do
    expect(without_ready.valid_transition?("received", "in_preparation", withdrawal: true)).to be false
  end
end
