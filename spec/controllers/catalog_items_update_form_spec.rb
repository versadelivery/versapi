require "rails_helper"

# Reproduz o payload que o EditItemModal (versafront) envia no PUT /catalog_items/:id
RSpec.describe CatalogItemsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  # Campos que o formulário sempre manda, mesmo sem o usuário mexer neles
  def form_params(item, extra = {})
    {
      id: item.id.to_s,
      name: item.name,
      description: item.description.to_s,
      catalog_group_id: item.catalog_group_id.to_s,
      item_type: item.item_type,
      price: item.price.to_s,
      price_with_discount: item.price_with_discount.to_s,
      new_tag: item.new_tag.to_s,
      best_seller_tag: item.best_seller_tag.to_s,
      highlight: item.highlight.to_s,
      promotion_tag: item.promotion_tag.to_s,
      sunday_active: "true", monday_active: "true", tuesday_active: "true", wednesday_active: "true",
      thursday_active: "true", friday_active: "true", saturday_active: "true",
      active: "true",
      ingredient_ids: [ "" ],
      prepare_methods_limit: "",
      assembly_pricing_mode: "sum"
    }.merge(extra)
  end

  describe "PUT #update (payload do formulario)" do
    let!(:item) { create(:catalog_item, catalog_group: catalog_group, price: 12.0, price_with_discount: nil) }

    it "salva um item simples" do
      put :update, params: form_params(item, name: "Novo nome")
      expect(response).to have_http_status(:ok), response.body
    end

    context "removendo todos os modos de preparo (switch desligado)" do
      let!(:m1) { item.catalog_item_prepare_methods.create!(name: "Peça inteira") }
      let!(:m2) { item.catalog_item_prepare_methods.create!(name: "Bife") }

      it "apaga os modos de preparo" do
        put :update, params: form_params(item,
          catalog_item_prepare_methods_attributes: {
            "0" => { id: m1.id.to_s, _destroy: "true" },
            "1" => { id: m2.id.to_s, _destroy: "true" }
          })
        expect(response).to have_http_status(:ok), response.body
        expect(item.catalog_item_prepare_methods.reload).to be_empty
      end

      it "apaga mesmo quando ja existem pedidos usando esses modos" do
        order = create(:order, shop: shop)
        oi = create(:order_item, order: order, catalog_item: item)
        oi.order_item_prepare_methods.create!(catalog_item_prepare_method: m1, name: m1.name)

        put :update, params: form_params(item,
          catalog_item_prepare_methods_attributes: { "0" => { id: m1.id.to_s, _destroy: "true" }, "1" => { id: m2.id.to_s, _destroy: "true" } })

        expect(response).to have_http_status(:ok), response.body
        expect(oi.order_item_prepare_methods.reload.first.name).to eq("Peça inteira")
      end

      it "apaga mesmo com limite de modos de preparo configurado" do
        item.update!(prepare_methods_limit: 1)
        put :update, params: form_params(item,
          catalog_item_prepare_methods_attributes: { "0" => { id: m1.id.to_s, _destroy: "true" }, "1" => { id: m2.id.to_s, _destroy: "true" } })
        expect(response).to have_http_status(:ok), response.body
      end
    end

    context "tag Promoção" do
      it "recusa ligar a tag sem preço promocional, dizendo qual campo e por quê" do
        put :update, params: form_params(item, promotion_tag: "true", price_with_discount: "")

        expect(response).to have_http_status(:unprocessable_entity)
        body = JSON.parse(response.body)
        expect(body["error"]).to eq("Tag Promoção: requer que o preço com desconto seja preenchido")
        expect(body["fields"]).to eq("promotion_tag" => [ "requer que o preço com desconto seja preenchido" ])
        expect(item.reload.promotion_tag).to be false
      end

      context "item antigo que já está salvo com a tag e sem preço promocional" do
        let!(:legacy) do
          create(:catalog_item, catalog_group: catalog_group, price: 12.0, price_with_discount: nil).tap do |i|
            i.update_columns(promotion_tag: true)
          end
        end

        it "continua podendo ser ativado/desativado" do
          put :update, params: { id: legacy.id, active: "false" }
          expect(response).to have_http_status(:ok), response.body
          expect(legacy.reload.active).to be false
        end

        it "continua podendo apagar modos de preparo" do
          m = legacy.catalog_item_prepare_methods.create!(name: "Bife")
          put :update, params: form_params(legacy, promotion_tag: "true", price_with_discount: "",
            catalog_item_prepare_methods_attributes: { "0" => { id: m.id.to_s, _destroy: "true" } })
          expect(response).to have_http_status(:ok), response.body
          expect(legacy.catalog_item_prepare_methods.reload).to be_empty
        end

        it "recusa mudar o preço sem corrigir a promoção" do
          put :update, params: form_params(legacy, promotion_tag: "true", price_with_discount: "", price: "15")
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end

    context "erros que antes viravam 500" do
      it "id de modo de preparo que não pertence ao item" do
        other = create(:catalog_item, catalog_group: catalog_group)
        foreign = other.catalog_item_prepare_methods.create!(name: "De outro item")

        put :update, params: form_params(item,
          catalog_item_prepare_methods_attributes: { "0" => { id: foreign.id.to_s, _destroy: "true" } })

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to include("Recarregue a página")
        expect(foreign.reload).to be_present
      end

      it "ingrediente que não existe mais" do
        put :update, params: form_params(item, ingredient_ids: [ "999999" ])
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to include("recarregue a página")
      end

      it "nome repetido no grupo, em português" do
        create(:catalog_item, catalog_group: catalog_group, name: "Picanha")
        put :update, params: form_params(item, name: "Picanha")
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to eq("Nome: já existe um item com esse nome neste grupo")
      end

      it "campo de modo de preparo em branco informa o campo aninhado" do
        put :update, params: form_params(item,
          catalog_item_prepare_methods_attributes: { "0" => { name: "" } })
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to eq("Modo de preparo (Nome): não pode ficar em branco")
      end
    end

    context "referências de outra loja" do
      let(:other_shop) { create(:shop, approved: true) }

      it "não deixa mover o item para um grupo de outra loja" do
        foreign_group = create(:catalog_group, shop: other_shop)

        put :update, params: form_params(item, catalog_group_id: foreign_group.id.to_s)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to eq("Grupo: não encontrado")
        expect(item.reload.catalog_group_id).to eq(catalog_group.id)
      end

      it "não deixa criar item em grupo de outra loja" do
        foreign_group = create(:catalog_group, shop: other_shop)

        post :create, params: form_params(item, catalog_group_id: foreign_group.id.to_s, name: "Novo").except(:id)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(CatalogItem.where(name: "Novo")).to be_empty
      end

      it "não deixa ligar ingrediente de outra loja" do
        foreign = Ingredient.create!(shop: other_shop, name: "Alheio")

        put :update, params: form_params(item, ingredient_ids: [ foreign.id.to_s ])

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to eq("Ingredientes: não encontrado(s); recarregue a página e tente novamente")
        expect(item.reload.ingredients).to be_empty
      end

      it "não deixa ligar lista de complementos de outra loja" do
        foreign = CatalogComplementGroup.create!(shop: other_shop, name: "Alheia")

        put :update, params: form_params(item, catalog_complement_group_ids: [ foreign.id.to_s ])

        expect(response).to have_http_status(:unprocessable_entity)
        expect(item.reload.catalog_complement_groups).to be_empty
      end

      it "aceita grupo, ingrediente e complemento da própria loja" do
        other_group = create(:catalog_group, shop: shop)
        mine = Ingredient.create!(shop: shop, name: "Meu")
        comp = CatalogComplementGroup.create!(shop: shop, name: "Minha")

        put :update, params: form_params(item, catalog_group_id: other_group.id.to_s, ingredient_ids: [ "", mine.id.to_s ],
                                               catalog_complement_group_ids: [ comp.id.to_s ])

        expect(response).to have_http_status(:ok), response.body
        expect(item.reload.ingredients).to eq([ mine ])
      end
    end

    it "mostra 404 (e não DoubleRenderError) ao consultar item inexistente" do
      get :show, params: { id: 0 }
      expect(response).to have_http_status(:not_found)
    end

    it "não deixa editar item de outra loja" do
      other_group = create(:catalog_group, shop: create(:shop, approved: true))
      foreign_item = create(:catalog_item, catalog_group: other_group, name: "Alheio")

      put :update, params: { id: foreign_item.id, name: "Invadido" }

      expect(response).to have_http_status(:not_found)
      expect(foreign_item.reload.name).to eq("Alheio")
    end

    context "item com preço promocional salvo" do
      let!(:promo) { create(:catalog_item, catalog_group: catalog_group, price: 12.0, price_with_discount: 10.0, promotion_tag: true) }

      it "salva sem alterar preços" do
        put :update, params: form_params(promo, price_with_discount: "10.0")
        expect(response).to have_http_status(:ok), response.body
      end
    end

    context "item por peso" do
      let!(:kg) { create(:catalog_item, catalog_group: catalog_group, item_type: :weight_per_kg, price: 12.0, price_with_discount: nil, min_weight: 0.5, max_weight: 10, measure_interval: 0.1) }

      it "salva com campos de peso" do
        put :update, params: form_params(kg, min_weight: "0.5", max_weight: "10", measure_interval: "0.1")
        expect(response).to have_http_status(:ok), response.body
      end
    end

    context "com extras e etapas existentes" do
      let!(:extra) { item.catalog_item_extras.create!(name: "Queijo", price: 3) }
      let!(:step) { item.catalog_item_steps.create!(name: "Ponto", required: true) }
      let!(:opt) { step.catalog_item_step_options.create!(name: "Mal passado", price: 0) }

      it "reenvia ids existentes" do
        put :update, params: form_params(item,
          catalog_item_extras_attributes: { "0" => { id: extra.id.to_s, name: "Queijo", price: "3" } },
          catalog_item_steps_attributes: { "0" => {
            id: step.id.to_s, name: "Ponto", required: "true",
            catalog_item_step_options_attributes: { "0" => { id: opt.id.to_s, name: "Mal passado", price: "0" } }
          } })
        expect(response).to have_http_status(:ok), response.body
      end

      it "desliga extras e etapas (_destroy)" do
        put :update, params: form_params(item,
          catalog_item_extras_attributes: { "0" => { id: extra.id.to_s, _destroy: "true" } },
          catalog_item_steps_attributes: { "0" => { id: step.id.to_s, _destroy: "true" } })
        expect(response).to have_http_status(:ok), response.body
        expect(item.catalog_item_extras.reload).to be_empty
        expect(item.catalog_item_steps.reload).to be_empty
      end
    end

    context "frete grátis por produto" do
      let!(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0) }
      let!(:centro) { delivery_config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 3.0) }

      it "salva frete grátis para bairros selecionados e limpa ao desativar" do
        put :update, params: form_params(
          item,
          free_delivery_enabled: "true",
          free_delivery_scope: "selected_neighborhoods",
          free_delivery_neighborhood_ids: [ centro.id.to_s ]
        )
        expect(response).to have_http_status(:ok), response.body
        expect(item.reload.free_delivery_enabled).to be true
        expect(item.free_delivery_scope).to eq("selected_neighborhoods")
        expect(item.free_delivery_neighborhood_ids).to eq([ centro.id ])

        put :update, params: form_params(
          item,
          free_delivery_enabled: "false",
          free_delivery_scope: "all_areas",
          free_delivery_neighborhood_ids: [ "" ]
        )
        expect(response).to have_http_status(:ok), response.body
        expect(item.reload.free_delivery_enabled).to be false
        expect(item.free_delivery_neighborhood_ids).to be_empty
      end

      it "exige pelo menos um bairro quando escopo é selected_neighborhoods" do
        put :update, params: form_params(
          item,
          free_delivery_enabled: "true",
          free_delivery_scope: "selected_neighborhoods",
          free_delivery_neighborhood_ids: [ "" ]
        )
        expect(response).to have_http_status(:unprocessable_entity)
        body = JSON.parse(response.body)
        expect(body["fields"]["free_delivery_neighborhood_ids"]).to be_present
      end

      it "recusa bairro de outra loja" do
        other_shop = create(:shop, approved: true)
        other_cfg = other_shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0)
        foreign_hood = other_cfg.shop_delivery_neighborhoods.create!(name: "Alheio", amount: 4.0)

        put :update, params: form_params(
          item,
          free_delivery_enabled: "true",
          free_delivery_scope: "selected_neighborhoods",
          free_delivery_neighborhood_ids: [ foreign_hood.id.to_s ]
        )
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to include("Bairros de frete grátis")
      end

      it "valida distância máxima positiva quando escopo é max_distance" do
        put :update, params: form_params(
          item,
          free_delivery_enabled: "true",
          free_delivery_scope: "max_distance",
          free_delivery_max_distance_km: "0"
        )
        expect(response).to have_http_status(:unprocessable_entity)

        put :update, params: form_params(
          item,
          free_delivery_enabled: "true",
          free_delivery_scope: "max_distance",
          free_delivery_max_distance_km: "5.5"
        )
        expect(response).to have_http_status(:ok), response.body
        expect(item.reload.free_delivery_max_distance_km).to eq(5.5)
      end
    end
  end
end
