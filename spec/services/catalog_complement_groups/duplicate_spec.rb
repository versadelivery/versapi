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
end
