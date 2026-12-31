require "rails_helper"

RSpec.describe Shops::Interactors::AdminUpdate do
  let(:shop) { create(:shop, approved: true, name: "Loja Antiga", cellphone: "(85) 98888-0001", address: "Rua livre, perto da praça") }
  let!(:owner) { create(:user, shop: shop, email: "dono@example.com", password: "123456") }

  def call(shop_params: {}, owner_params: {})
    described_class.call(shop: shop, shop_params: shop_params, owner_params: owner_params)
  end

  it "troca nome e e-mail do dono mantendo a senha" do
    result = call(owner_params: { name: "  Novo Dono ", email: " NOVO@Example.com " })

    expect(result).to be_success
    expect(owner.reload).to have_attributes(name: "Novo Dono", email: "novo@example.com")
    expect(owner.authenticate("123456")).to be_truthy
  end

  it "grava cada telefone no seu campo" do
    call(shop_params: { cellphone: "(85) 97777-1111" }, owner_params: { phone: "(85) 96666-2222" })

    expect(shop.reload.cellphone).to eq("(85) 97777-1111")
    expect(owner.reload.phone).to eq("(85) 96666-2222")

    call(owner_params: { phone: "" })
    expect(owner.reload.phone).to be_nil
  end

  it "troca o nome sem mudar o link" do
    expect { call(shop_params: { name: "Loja Nova" }) }.not_to change { shop.reload.slug }
    expect(shop.name).to eq("Loja Nova")
  end

  it "troca o endereço e o texto livre junto" do
    call(shop_params: { address_street: "Rua B", address_number: "20", address_neighborhood: "Centro", address_city: "Itapajé", address_state: "ce" })

    expect(shop.reload).to have_attributes(address_state: "CE", address: "Rua B, 20 - Centro, Itapajé/CE")
  end

  it "não toca no texto livre quando o endereço estruturado não muda" do
    call(shop_params: { cellphone: "85977771111", address_street: "", address_state: "" })

    expect(shop.reload.address).to eq("Rua livre, perto da praça")
  end

  it "não grava nada da loja quando o e-mail é de outra conta" do
    create(:user, email: "outro@example.com")

    result = call(shop_params: { name: "Não Pode" }, owner_params: { email: " OUTRO@example.com " })

    expect(result.error).to eq("Este e-mail já está cadastrado em outra conta.")
    expect(shop.reload.name).to eq("Loja Antiga")
    expect(owner.reload.email).to eq("dono@example.com")
  end

  it "responde com a mesma frase quando o índice barra o e-mail" do
    allow_any_instance_of(User).to receive(:update!).and_raise(ActiveRecord::RecordNotUnique.new("index_users_on_normalized_email"))

    expect(call(owner_params: { email: "x@example.com" }).error).to eq("Este e-mail já está cadastrado em outra conta.")
  end

  it "recusa telefone de outra loja salvo em outro formato" do
    create(:shop, cellphone: "85911112222")

    result = call(shop_params: { cellphone: "(85) 91111-2222" })

    expect(result.error).to eq("Este telefone já está cadastrado em outra loja.")
    expect(shop.reload.cellphone).to eq("(85) 98888-0001")
  end

  it "responde em português a cada dado inválido" do
    create(:shop, group: shop.group, name: "Outra Loja")
    invalid = "Endereço inválido: confira o tamanho dos campos e a UF."
    phone = "Telefone inválido. Use DDD e número."

    {
      { shop_params: { name: "Outra Loja" } } => "Já existe uma loja com este nome.",
      { shop_params: { name: "  " } } => "Informe o nome.",
      { owner_params: { name: "" } } => "Informe o nome.",
      { owner_params: { email: "sem-arroba" } } => "E-mail inválido.",
      { owner_params: { email: "" } } => "E-mail inválido.",
      { shop_params: { cellphone: "" } } => phone,
      { shop_params: { cellphone: "9999-0000" } } => phone,
      { owner_params: { phone: "123" } } => phone,
      { shop_params: { address_state: "CEA" } } => invalid,
      { shop_params: { address_number: "1" * 21 } } => invalid
    }.each do |params, message|
      expect(call(**params).error).to eq(message), "#{params} deveria responder #{message}"
      shop.reload
    end

    expect(shop).to have_attributes(name: "Loja Antiga", cellphone: "(85) 98888-0001", address_state: nil)
  end

  it "invalida o link de redefinir senha só quando o e-mail muda" do
    owner.update!(reset_password_token: "abc", reset_password_sent_at: Time.current)

    call(owner_params: { email: "DONO@example.com", name: "Outro nome" })
    expect(owner.reload.reset_password_token).to eq("abc")

    call(owner_params: { email: "novo@example.com" })
    expect(owner.reload).to have_attributes(reset_password_token: nil, reset_password_sent_at: nil)
  end

  it "edita a loja sem dono e recusa dados de dono" do
    owner.destroy!

    expect(call(shop_params: { name: "Sem Dono" })).to be_success
    expect(call(shop_params: { name: "Outro" }, owner_params: { name: "X" }).error).to eq("Esta loja não tem dono cadastrado.")
    expect(shop.reload.name).to eq("Sem Dono")
  end

  it "com dois donos edita o de menor id" do
    second = create(:user, shop: shop)
    owner.update!(name: "Primeiro") # reordena a linha no Postgres

    expect { call(owner_params: { name: "Editado" }) }.not_to change { second.reload.name }
    expect(owner.reload.name).to eq("Editado")
  end
end
