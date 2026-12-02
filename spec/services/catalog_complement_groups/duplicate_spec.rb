require "rails_helper"

RSpec.describe CatalogComplementGroups::Interactors::Duplicate do
  let(:shop) { create(:shop) }
  let(:group) { shop.catalog_complement_groups.create!(name: "Borda") }

  before do
    group.catalog_complement_options.create!(name: "Zebra", price: 2, position: 1)
    group.catalog_complement_options.create!(name: "Abacaxi", price: 3, position: 2)
  end

  it "copia a lista com as opções na mesma ordem" do
    result = described_class.call(group: group)

    expect(result).to be_success
    expect(result.duplicated_group.name).to eq("Borda (Cópia)")
    expect(result.duplicated_group.catalog_complement_options.map(&:name)).to eq(%w[Zebra Abacaxi])
  end

  it "numera as cópias seguintes sem repetir nome" do
    2.times { described_class.call(group: group) }

    expect(shop.catalog_complement_groups.pluck(:name)).to include("Borda (Cópia)", "Borda (Cópia 2)")
  end

  it "mantém a ordem salva e põe opção nova no fim" do
    group.catalog_complement_options.create!(name: "Nova", price: 1)

    expect(group.reload.catalog_complement_options.map(&:name)).to eq(%w[Zebra Abacaxi Nova])
  end

  it "duplica mesmo quando há opção legada com preço nulo ou negativo" do
    opt_nil = group.catalog_complement_options.create!(name: "Sem preço", price: 0, position: 3)
    opt_neg = group.catalog_complement_options.create!(name: "Negativo", price: 0, position: 4)
    opt_nil.update_column(:price, nil)
    opt_neg.update_column(:price, -5)

    result = described_class.call(group: group.reload)

    expect(result).to be_success
    copied = result.duplicated_group.catalog_complement_options.index_by(&:name)
    expect(copied["Sem preço"].price).to eq(0)
    expect(copied["Negativo"].price).to eq(0)
  end

  it "duplica lista sem opções" do
    empty_group = shop.catalog_complement_groups.create!(name: "Vazia")

    result = described_class.call(group: empty_group)

    expect(result).to be_success
    expect(result.duplicated_group.name).to eq("Vazia (Cópia)")
    expect(result.duplicated_group.catalog_complement_options).to be_empty
  end

  it "não estoura o limite de 255 caracteres ao duplicar lista com nome longo" do
    long_group = shop.catalog_complement_groups.create!(name: "A" * 255)

    first = described_class.call(group: long_group)
    second = described_class.call(group: long_group)

    expect(first).to be_success
    expect(second).to be_success
    expect(first.duplicated_group.name.length).to be <= 255
    expect(second.duplicated_group.name.length).to be <= 255
    expect(first.duplicated_group.name).to end_with(" (Cópia)")
    expect(second.duplicated_group.name).to end_with(" (Cópia 2)")
  end

  it "não herda vínculos com itens do catálogo" do
    catalog_group = create(:catalog_group, shop: shop)
    item = create(:catalog_item, catalog_group: catalog_group)
    item.catalog_complement_groups << group

    result = described_class.call(group: group)

    expect(result).to be_success
    expect(result.duplicated_group.catalog_items).to be_empty
  end
end
