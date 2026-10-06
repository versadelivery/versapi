require 'rails_helper'

RSpec.describe CatalogItems::Interactors::Create do
  describe '.call' do
    let(:shop) { create(:shop) }
    let(:catalog_group) { create(:catalog_group, shop: shop) }

    let(:valid_params) do
      {
        name: 'Item Teste',
        description: 'Descrição teste',
        item_type: 'unit',
        price: 10.0,
        catalog_group_id: catalog_group.id,
        catalog_item_extras_attributes: [
          { name: 'Extra 1', price: 5.0 }
        ],
        catalog_item_prepare_methods_attributes: [
          { name: 'Método 1' }
        ],
        catalog_item_steps_attributes: [
          {
            name: 'Passo 1',
            catalog_item_step_options_attributes: [
              { name: 'Opção 1' }
            ]
          }
        ]
      }
    end

    context 'when params are valid' do
      it 'creates a catalog item with all associations' do
        result = described_class.call(catalog_group: catalog_group, params: valid_params)

        expect(result).to be_success
        expect(result.catalog_item).to be_persisted
        expect(result.catalog_item.catalog_item_extras.count).to eq(1)
        expect(result.catalog_item.catalog_item_prepare_methods.count).to eq(1)
        expect(result.catalog_item.catalog_item_steps.count).to eq(1)
        expect(result.catalog_item.catalog_item_steps.first.catalog_item_step_options.count).to eq(1)
      end
    end

    context 'when params are invalid' do
      let(:invalid_params) { valid_params.merge(name: nil) }

      it 'fails and returns errors' do
        result = described_class.call(catalog_group: catalog_group, params: invalid_params)

        expect(result).to be_failure
        expect(result.error).to eq("Nome: não pode ficar em branco")
        expect(result.fields).to eq("name" => [ "não pode ficar em branco" ])
      end
    end
  end
end
