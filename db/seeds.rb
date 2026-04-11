# frozen_string_literal: true

# =============================================================================
# VERSA - Seed Data
# =============================================================================
# 3 Lojas de demo com faturamento distribuído em diferentes tiers de cobrança
# =============================================================================

require "open-uri"
require "net/http"

puts "🌱 Iniciando seed..."

# =============================================================================
# Helper para anexar imagens via URL
# =============================================================================
def attach_image(record, url)
  uri = URI.parse(url)
  filename = File.basename(uri.path).presence || "image.jpg"
  downloaded = URI.open(url)  # rubocop:disable Security/Open
  record.image.attach(io: downloaded, filename: filename, content_type: "image/jpeg")
  puts "  📷 Imagem anexada: #{filename}"
rescue StandardError => e
  puts "  ⚠️  Erro ao anexar imagem: #{e.message}"
end

# =============================================================================
# Super Admin
# =============================================================================
SuperAdmin.find_or_create_by!(email: "admin@versa.com") do |admin|
  admin.name = "Super Admin"
  admin.password = "versa@123"
  puts "✅ Super Admin criado: admin@versa.com / versa@123"
end

# =============================================================================
# Customers
# =============================================================================
puts "\n👥 Criando clientes..."

customers = [
  { name: "João Silva", email: "joao@email.com", cellphone: "11999990001", password: "123456" },
  { name: "Maria Santos", email: "maria@email.com", cellphone: "11999990002", password: "123456" },
  { name: "Pedro Oliveira", email: "pedro@email.com", cellphone: "11999990003", password: "123456" },
  { name: "Ana Costa", email: "ana@email.com", cellphone: "11999990004", password: "123456" },
  { name: "Lucas Ferreira", email: "lucas@email.com", cellphone: "11999990005", password: "123456" },
  { name: "Camila Souza", email: "camila@email.com", cellphone: "11999990006", password: "123456" },
  { name: "Rafael Lima", email: "rafael@email.com", cellphone: "11999990007", password: "123456" },
  { name: "Juliana Almeida", email: "juliana@email.com", cellphone: "11999990008", password: "123456" },
  { name: "Bruno Rodrigues", email: "bruno@email.com", cellphone: "11999990009", password: "123456" },
  { name: "Fernanda Martins", email: "fernanda@email.com", cellphone: "11999990010", password: "123456" }
].map do |attrs|
  Customer.find_or_create_by!(email: attrs[:email]) do |c|
    c.name = attrs[:name]
    c.cellphone = attrs[:cellphone]
    c.password = attrs[:password]
  end
end
puts "✅ #{customers.size} clientes criados"

# =============================================================================
# LOJA 1 - PIZZARIA DON GIUSEPPE
# =============================================================================
puts "\n🍕 Criando Pizzaria Don Giuseppe..."

pizzaria = Shop.find_or_create_by!(name: "Pizzaria Don Giuseppe") do |s|
  s.cellphone = "11988880001"
  s.email = "contato@dongiuseppe.com.br"
  s.address = "Rua das Palmeiras, 123 - Vila Madalena, São Paulo - SP"
  s.description = "A melhor pizzaria artesanal de São Paulo! Massa feita diariamente com farinha importada da Itália, molho de tomates San Marzano e ingredientes selecionados. Tradição desde 1998."
  s.approved = true
  s.approved_at = Time.current
end

attach_image(pizzaria, "https://images.unsplash.com/photo-1513104890138-7c749659a591?w=800&q=80")

# Configs
ShopScheduleConfig.find_or_create_by!(shop: pizzaria) do |c|
  # Pizzaria: fecha segunda, funciona à noite
  c.sunday_active = true;    c.sunday_open = "18:00";    c.sunday_close = "23:30"
  c.monday_active = false;   c.monday_open = "18:00";    c.monday_close = "23:00"
  c.tuesday_active = true;   c.tuesday_open = "18:00";   c.tuesday_close = "23:30"
  c.wednesday_active = true; c.wednesday_open = "18:00";  c.wednesday_close = "23:30"
  c.thursday_active = true;  c.thursday_open = "18:00";   c.thursday_close = "23:30"
  c.friday_active = true;    c.friday_open = "18:00";     c.friday_close = "00:30"
  c.saturday_active = true;  c.saturday_open = "18:00";   c.saturday_close = "00:30"
end

ShopPaymentConfig.find_or_create_by!(shop: pizzaria) do |c|
  c.cash = true; c.debit = true; c.credit = true; c.manual_pix = true
end

pizzaria_delivery = ShopDeliveryConfig.find_or_create_by!(shop: pizzaria) do |c|
  c.delivery_fee_kind = :per_neighborhood
  c.amount = 8.0
  c.min_value_free_delivery = 80.0
  c.minimum_order_value = 35.0
end

[ "Vila Madalena", "Pinheiros", "Perdizes", "Pompeia", "Sumaré", "Lapa" ].each_with_index do |bairro, i|
  ShopDeliveryNeighborhood.find_or_create_by!(shop_delivery_config: pizzaria_delivery, name: bairro) do |n|
    n.amount = [ 5.0, 7.0, 8.0, 9.0, 10.0, 12.0 ][i]
    n.min_value_free_delivery = [ 60.0, 70.0, 80.0, 80.0, 90.0, 100.0 ][i]
  end
end

# Users
User.find_or_create_by!(email: "giuseppe@dongiuseppe.com.br") do |u|
  u.name = "Giuseppe Rossi"
  u.password = "123456"
  u.role = :owner
  u.shop = pizzaria
end
User.find_or_create_by!(email: "marcos@dongiuseppe.com.br") do |u|
  u.name = "Marcos Pizzaiolo"
  u.password = "123456"
  u.role = :employee
  u.shop = pizzaria
end
User.find_or_create_by!(email: "entrega@dongiuseppe.com.br") do |u|
  u.name = "Carlos Entregador"
  u.password = "123456"
  u.role = :delivery_man
  u.shop = pizzaria
end

# Grupos e Itens
# --- Pizzas Tradicionais ---
g_trad = CatalogGroup.find_or_create_by!(shop: pizzaria, name: "Pizzas Tradicionais") do |g|
  g.description = "Nossas pizzas clássicas com massa artesanal"
  g.priority = 1
  g.active = true
end
attach_image(g_trad, "https://images.unsplash.com/photo-1574071318508-1cdbab80d002?w=600&q=80")

pizzas_trad = [
  {
    name: "Margherita", price: 52.90, description: "Molho de tomate San Marzano, mussarela de búfala, manjericão fresco e azeite extra virgem",
    highlight: true, best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1604068549290-dea0e4a305ca?w=600&q=80"
  },
  {
    name: "Calabresa", price: 48.90, description: "Calabresa artesanal fatiada, cebola roxa, azeitonas pretas e orégano",
    best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=600&q=80"
  },
  {
    name: "Quatro Queijos", price: 56.90, description: "Mussarela, gorgonzola, parmesão e catupiry",
    image: "https://images.unsplash.com/photo-1571407970349-bc81e7e96d47?w=600&q=80"
  },
  {
    name: "Portuguesa", price: 52.90, description: "Presunto, ovo, cebola, azeitona, ervilha e mussarela",
    image: "https://images.unsplash.com/photo-1593560708920-61dd98c46a4e?w=600&q=80"
  },
  {
    name: "Pepperoni", price: 54.90, description: "Pepperoni importado, mussarela e molho de tomate especial",
    new_tag: true,
    image: "https://images.unsplash.com/photo-1628840042765-356cda07504e?w=600&q=80"
  },
  {
    name: "Frango com Catupiry", price: 50.90, description: "Frango desfiado temperado, catupiry cremoso e milho verde",
    image: "https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=600&q=80"
  },
  {
    name: "Napolitana", price: 49.90, description: "Tomate fatiado, mussarela, parmesão ralado e manjericão",
    image: "https://images.unsplash.com/photo-1604068549290-dea0e4a305ca?w=600&q=80"
  }
]

pizzas_trad.each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_trad, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
  attach_image(item, attrs[:image])

  # Extras para pizzas
  [ "Borda recheada de catupiry (+R$8)", "Borda recheada de cheddar (+R$8)" ].each do |extra_name|
    price = 8.00
    CatalogItemExtra.find_or_create_by!(catalog_item: item, name: extra_name) do |e|
      e.price = price
    end
  end

  # Step: Tamanho
  step_tamanho = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Tamanho")
  [ "Média (6 fatias)", "Grande (8 fatias)", "Família (12 fatias)" ].each do |opt|
    CatalogItemStepOption.find_or_create_by!(catalog_item_step: step_tamanho, name: opt)
  end
end

# --- Pizzas Especiais ---
g_esp = CatalogGroup.find_or_create_by!(shop: pizzaria, name: "Pizzas Especiais") do |g|
  g.description = "Criações exclusivas do Chef Giuseppe"
  g.priority = 2
  g.active = true
end
attach_image(g_esp, "https://images.unsplash.com/photo-1565299585323-38d6b0865b47?w=600&q=80")

pizzas_esp = [
  {
    name: "Trufada", price: 79.90, description: "Mussarela de búfala, cogumelos paris, azeite trufado e rúcula fresca",
    highlight: true, new_tag: true,
    image: "https://images.unsplash.com/photo-1571407970349-bc81e7e96d47?w=600&q=80"
  },
  {
    name: "Parma com Rúcula", price: 68.90, description: "Presunto de Parma, rúcula, tomate cereja, lascas de parmesão e redução de balsâmico",
    image: "https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=600&q=80"
  },
  {
    name: "Salmão Premium", price: 74.90, description: "Salmão defumado, cream cheese, alcaparras, cebola roxa e dill",
    image: "https://images.unsplash.com/photo-1593560708920-61dd98c46a4e?w=600&q=80"
  },
  {
    name: "Camarão", price: 72.90, description: "Camarões grelhados, catupiry, tomate seco e manjericão",
    image: "https://images.unsplash.com/photo-1565299585323-38d6b0865b47?w=600&q=80"
  }
]

pizzas_esp.each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_esp, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
  attach_image(item, attrs[:image])

  CatalogItemExtra.find_or_create_by!(catalog_item: item, name: "Borda recheada de catupiry (+R$8)") { |e| e.price = 8.00 }

  step_tamanho = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Tamanho")
  [ "Grande (8 fatias)", "Família (12 fatias)" ].each do |opt|
    CatalogItemStepOption.find_or_create_by!(catalog_item_step: step_tamanho, name: opt)
  end
end

# --- Bebidas Pizzaria ---
g_beb_pizza = CatalogGroup.find_or_create_by!(shop: pizzaria, name: "Bebidas") do |g|
  g.description = "Bebidas para acompanhar sua pizza"
  g.priority = 3
  g.active = true
end

[
  { name: "Coca-Cola 2L", price: 14.90, description: "Coca-Cola original 2 litros" },
  { name: "Guaraná Antarctica 2L", price: 12.90, description: "Guaraná Antarctica 2 litros" },
  { name: "Suco de Laranja 1L", price: 15.90, description: "Suco natural de laranja" },
  { name: "Água Mineral 500ml", price: 4.90, description: "Água mineral sem gás" },
  { name: "Cerveja Heineken 600ml", price: 18.90, description: "Cerveja Heineken long neck 600ml" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_beb_pizza, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Sobremesas Pizzaria ---
g_sob_pizza = CatalogGroup.find_or_create_by!(shop: pizzaria, name: "Sobremesas") do |g|
  g.description = "Doces para fechar com chave de ouro"
  g.priority = 4
  g.active = true
end

[
  { name: "Pizza de Chocolate", price: 45.90, description: "Massa de pizza com chocolate ao leite, morango e leite condensado", promotion_tag: true, price_with_discount: 38.90 },
  { name: "Pizza de Banana", price: 42.90, description: "Banana caramelizada com canela, leite condensado e sorvete de creme" },
  { name: "Petit Gâteau", price: 28.90, description: "Bolinho de chocolate com centro cremoso, servido com sorvete de baunilha" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_sob_pizza, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.price_with_discount = attrs[:price_with_discount]
    i.item_type = :unit
    i.promotion_tag = attrs[:promotion_tag] || false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

puts "✅ Pizzaria Don Giuseppe criada com #{pizzaria.catalog_groups.count} grupos"

# =============================================================================
# LOJA 2 - BURGER HOUSE
# =============================================================================
puts "\n🍔 Criando Burger House..."

burger = Shop.find_or_create_by!(name: "Burger House") do |s|
  s.cellphone = "11988880002"
  s.email = "contato@burgerhouse.com.br"
  s.address = "Av. Paulista, 1500 - Bela Vista, São Paulo - SP"
  s.description = "Hambúrgueres artesanais com blend exclusivo de carnes nobres. Pães brioche feitos na casa, molhos autorais e batatas rústicas. O melhor smash burger da Paulista!"
  s.approved = true
  s.approved_at = Time.current
end

attach_image(burger, "https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=800&q=80")

ShopScheduleConfig.find_or_create_by!(shop: burger) do |c|
  c.sunday_active = true;    c.sunday_open = "11:30";    c.sunday_close = "22:00"
  c.monday_active = true;    c.monday_open = "11:30";    c.monday_close = "23:00"
  c.tuesday_active = true;   c.tuesday_open = "11:30";   c.tuesday_close = "23:00"
  c.wednesday_active = true; c.wednesday_open = "11:30";  c.wednesday_close = "23:00"
  c.thursday_active = true;  c.thursday_open = "11:30";   c.thursday_close = "23:00"
  c.friday_active = true;    c.friday_open = "11:30";     c.friday_close = "00:00"
  c.saturday_active = true;  c.saturday_open = "11:30";   c.saturday_close = "00:00"
end

ShopPaymentConfig.find_or_create_by!(shop: burger) do |c|
  c.cash = true; c.debit = true; c.credit = true; c.manual_pix = true
end

burger_delivery = ShopDeliveryConfig.find_or_create_by!(shop: burger) do |c|
  c.delivery_fee_kind = :fixed
  c.amount = 7.90
  c.min_value_free_delivery = 60.0
  c.minimum_order_value = 25.0
end

User.find_or_create_by!(email: "dono@burgerhouse.com.br") do |u|
  u.name = "Ricardo Burger"
  u.password = "123456"
  u.role = :owner
  u.shop = burger
end
User.find_or_create_by!(email: "gerente@burgerhouse.com.br") do |u|
  u.name = "Amanda Gerente"
  u.password = "123456"
  u.role = :manager
  u.shop = burger
end

# --- Smash Burgers ---
g_smash = CatalogGroup.find_or_create_by!(shop: burger, name: "Smash Burgers") do |g|
  g.description = "Nossos famosos smash burgers com blend de costela e fraldinha"
  g.priority = 1
  g.active = true
end
attach_image(g_smash, "https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=600&q=80")

smash_burgers = [
  {
    name: "Classic Smash", price: 32.90,
    description: "Pão brioche, blend 150g, queijo cheddar, alface, tomate, cebola roxa e molho da casa",
    highlight: true, best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=600&q=80"
  },
  {
    name: "Double Smash", price: 42.90,
    description: "Pão brioche, 2x blend 150g, duplo cheddar, bacon crocante, picles e molho especial",
    best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1553979459-d2229ba7433b?w=600&q=80"
  },
  {
    name: "BBQ Bacon Smash", price: 38.90,
    description: "Pão brioche, blend 150g, cheddar, bacon, cebola caramelizada e molho BBQ defumado",
    image: "https://images.unsplash.com/photo-1594212699903-ec8a3eca50f5?w=600&q=80"
  },
  {
    name: "Truffle Smash", price: 46.90,
    description: "Pão brioche, blend 150g, queijo brie, cogumelos salteados, rúcula e maionese trufada",
    highlight: true, new_tag: true,
    image: "https://images.unsplash.com/photo-1572802419224-296b0aeee0d9?w=600&q=80"
  },
  {
    name: "Chicken Crispy", price: 34.90,
    description: "Pão brioche, filé de frango empanado crocante, queijo prato, alface, tomate e maionese de ervas",
    image: "https://images.unsplash.com/photo-1606755962773-d324e0a13086?w=600&q=80"
  }
]

smash_burgers.each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_smash, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
  attach_image(item, attrs[:image])

  # Extras
  [
    [ "Adicional de Blend (+R$12)", 12.00 ],
    [ "Bacon Extra (+R$6)", 6.00 ],
    [ "Queijo Extra (+R$5)", 5.00 ],
    [ "Ovo Frito (+R$4)", 4.00 ]
  ].each do |name, price|
    CatalogItemExtra.find_or_create_by!(catalog_item: item, name: name) { |e| e.price = price }
  end

  # Ponto da carne
  step = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Ponto da Carne")
  [ "Mal Passado", "Ao Ponto", "Bem Passado" ].each do |opt|
    CatalogItemStepOption.find_or_create_by!(catalog_item_step: step, name: opt)
  end
end

# --- Acompanhamentos ---
g_acomp = CatalogGroup.find_or_create_by!(shop: burger, name: "Acompanhamentos") do |g|
  g.description = "Porções e acompanhamentos"
  g.priority = 2
  g.active = true
end

[
  { name: "Batata Frita Clássica", price: 18.90, description: "Batata frita crocante com sal e orégano" },
  { name: "Batata Rústica", price: 22.90, description: "Batata rústica com casca, páprica e alho" },
  { name: "Onion Rings", price: 24.90, description: "Anéis de cebola empanados e crocantes com molho ranch" },
  { name: "Nuggets (10 un)", price: 19.90, description: "Nuggets de frango crocantes" },
  { name: "Combo Fritas + Onion Rings", price: 29.90, description: "Mix de batata frita e anéis de cebola", promotion_tag: true, price_with_discount: 24.90 }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_acomp, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.price_with_discount = attrs[:price_with_discount]
    i.item_type = :unit
    i.promotion_tag = attrs[:promotion_tag] || false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Milkshakes ---
g_milk = CatalogGroup.find_or_create_by!(shop: burger, name: "Milkshakes") do |g|
  g.description = "Milkshakes artesanais com sorvete premium"
  g.priority = 3
  g.active = true
end

[
  { name: "Milkshake Ovomaltine", price: 22.90, description: "Milkshake cremoso com Ovomaltine crocante" },
  { name: "Milkshake Nutella", price: 24.90, description: "Milkshake de Nutella com chantilly" },
  { name: "Milkshake Morango", price: 20.90, description: "Milkshake de morango fresco com sorvete de creme" },
  { name: "Milkshake Oreo", price: 22.90, description: "Milkshake com biscoito Oreo triturado" }
].each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_milk, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end

  step = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Tamanho")
  [ "300ml", "500ml (+R$6)" ].each do |opt|
    CatalogItemStepOption.find_or_create_by!(catalog_item_step: step, name: opt)
  end
end

# --- Bebidas Burger ---
g_beb_burger = CatalogGroup.find_or_create_by!(shop: burger, name: "Bebidas") do |g|
  g.description = "Refrigerantes, sucos e cervejas"
  g.priority = 4
  g.active = true
end

[
  { name: "Coca-Cola Lata 350ml", price: 7.90, description: "Coca-Cola original lata" },
  { name: "Guaraná Lata 350ml", price: 6.90, description: "Guaraná Antarctica lata" },
  { name: "Sprite Lata 350ml", price: 6.90, description: "Sprite lata" },
  { name: "Água com Gás 500ml", price: 5.90, description: "Água mineral com gás" },
  { name: "IPA Artesanal 473ml", price: 16.90, description: "Cerveja IPA artesanal local" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_beb_burger, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

puts "✅ Burger House criada com #{burger.catalog_groups.count} grupos"

# =============================================================================
# LOJA 3 - AÇOUGUE BOM CORTE
# =============================================================================
puts "\n🥩 Criando Açougue Bom Corte..."

acougue = Shop.find_or_create_by!(name: "Açougue Bom Corte") do |s|
  s.cellphone = "11988880003"
  s.email = "contato@bomcorte.com.br"
  s.address = "Rua do Mercado, 456 - Centro, São Paulo - SP"
  s.description = "Carnes selecionadas de primeira qualidade. Cortes nobres, carnes maturadas e embutidos artesanais. Entrega no mesmo dia! Atendemos desde 1985."
  s.approved = true
  s.approved_at = Time.current
end

attach_image(acougue, "https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=800&q=80")

ShopScheduleConfig.find_or_create_by!(shop: acougue) do |c|
  # Açougue: seg-sab, abre cedo
  c.sunday_active = false;   c.sunday_open = "08:00";    c.sunday_close = "13:00"
  c.monday_active = true;    c.monday_open = "07:00";    c.monday_close = "18:00"
  c.tuesday_active = true;   c.tuesday_open = "07:00";   c.tuesday_close = "18:00"
  c.wednesday_active = true; c.wednesday_open = "07:00";  c.wednesday_close = "18:00"
  c.thursday_active = true;  c.thursday_open = "07:00";   c.thursday_close = "18:00"
  c.friday_active = true;    c.friday_open = "07:00";     c.friday_close = "18:00"
  c.saturday_active = true;  c.saturday_open = "07:00";   c.saturday_close = "14:00"
end

ShopPaymentConfig.find_or_create_by!(shop: acougue) do |c|
  c.cash = true; c.debit = true; c.credit = true; c.manual_pix = true
end

acougue_delivery = ShopDeliveryConfig.find_or_create_by!(shop: acougue) do |c|
  c.delivery_fee_kind = :fixed
  c.amount = 10.0
  c.min_value_free_delivery = 150.0
  c.minimum_order_value = 50.0
end

User.find_or_create_by!(email: "dono@bomcorte.com.br") do |u|
  u.name = "Seu Antônio"
  u.password = "123456"
  u.role = :owner
  u.shop = acougue
end
User.find_or_create_by!(email: "junior@bomcorte.com.br") do |u|
  u.name = "Antônio Júnior"
  u.password = "123456"
  u.role = :manager
  u.shop = acougue
end

# --- Cortes Bovinos ---
g_bovinos = CatalogGroup.find_or_create_by!(shop: acougue, name: "Cortes Bovinos") do |g|
  g.description = "Cortes bovinos selecionados de primeira"
  g.priority = 1
  g.active = true
end
attach_image(g_bovinos, "https://images.unsplash.com/photo-1603048297172-c92544798d5a?w=600&q=80")

[
  { name: "Picanha", price: 89.90, description: "Picanha bovina de primeira, peça inteira ou fatiada. Marmoreio perfeito para churrasco.", highlight: true, best_seller_tag: true, measure_interval: 0.1, min_weight: 0.5, max_weight: 2.5 },
  { name: "Contra Filé", price: 59.90, description: "Contra filé macio, ideal para grelhados e bifes", measure_interval: 0.1, min_weight: 0.3, max_weight: 3.0 },
  { name: "Filé Mignon", price: 99.90, description: "O corte mais nobre e macio. Perfeito para medalhões", highlight: true, measure_interval: 0.1, min_weight: 0.3, max_weight: 2.0 },
  { name: "Costela Bovina", price: 39.90, description: "Costela bovina para assados longos e churrascos", measure_interval: 0.5, min_weight: 1.0, max_weight: 5.0 },
  { name: "Fraldinha", price: 54.90, description: "Fraldinha suculenta, ótima para churrasco", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0 },
  { name: "Maminha", price: 59.90, description: "Maminha macia, ideal para grelhar", measure_interval: 0.1, min_weight: 0.5, max_weight: 2.0 },
  { name: "Alcatra", price: 52.90, description: "Alcatra de primeira para bifes e grelhados", best_seller_tag: true, measure_interval: 0.1, min_weight: 0.3, max_weight: 3.0 },
  { name: "Coxão Mole", price: 42.90, description: "Coxão mole para bifes do dia a dia", measure_interval: 0.1, min_weight: 0.3, max_weight: 3.0 },
  { name: "Acém", price: 34.90, description: "Acém moído ou em peça para ensopados e molhos", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0 },
  { name: "T-Bone Steak", price: 79.90, description: "Corte T-Bone com osso, para os amantes de churrasco americano", new_tag: true, measure_interval: 0.1, min_weight: 0.5, max_weight: 1.5 }
].each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_bovinos, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :weight_per_kg
    i.measure_interval = attrs[:measure_interval]
    i.min_weight = attrs[:min_weight]
    i.max_weight = attrs[:max_weight]
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = false
    i.active = true
    # Não funciona domingo
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end

  # Prepare methods para carnes
  [ "Peça inteira", "Fatiado", "Em cubos", "Moído" ].each do |method|
    CatalogItemPrepareMethod.find_or_create_by!(catalog_item: item, name: method)
  end
end

# --- Cortes Suínos ---
g_suinos = CatalogGroup.find_or_create_by!(shop: acougue, name: "Cortes Suínos") do |g|
  g.description = "Cortes suínos frescos e defumados"
  g.priority = 2
  g.active = true
end

[
  { name: "Costela Suína", price: 32.90, description: "Costela suína fresca para assar", measure_interval: 0.5, min_weight: 1.0, max_weight: 4.0 },
  { name: "Pernil Suíno", price: 24.90, description: "Pernil suíno com ou sem osso", measure_interval: 0.5, min_weight: 1.0, max_weight: 5.0 },
  { name: "Lombo Suíno", price: 29.90, description: "Lombo suíno inteiro ou fatiado", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0 },
  { name: "Bisteca Suína", price: 27.90, description: "Bisteca suína fatiada no ponto ideal", measure_interval: 0.1, min_weight: 0.5, max_weight: 2.0 },
  { name: "Bacon Artesanal", price: 54.90, description: "Bacon defumado artesanalmente na casa", highlight: true, best_seller_tag: true, measure_interval: 0.1, min_weight: 0.2, max_weight: 2.0 }
].each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_suinos, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :weight_per_kg
    i.measure_interval = attrs[:measure_interval]
    i.min_weight = attrs[:min_weight]
    i.max_weight = attrs[:max_weight]
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = false
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end

  [ "Peça inteira", "Fatiado" ].each do |method|
    CatalogItemPrepareMethod.find_or_create_by!(catalog_item: item, name: method)
  end
end

# --- Frangos ---
g_frangos = CatalogGroup.find_or_create_by!(shop: acougue, name: "Frangos") do |g|
  g.description = "Frangos e cortes de aves"
  g.priority = 3
  g.active = true
end

[
  { name: "Peito de Frango", price: 18.90, description: "Peito de frango sem osso e sem pele", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0 },
  { name: "Coxa e Sobrecoxa", price: 14.90, description: "Coxa e sobrecoxa de frango", measure_interval: 0.1, min_weight: 0.5, max_weight: 5.0 },
  { name: "Asa de Frango", price: 15.90, description: "Asas de frango para fritar ou assar", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0 },
  { name: "Frango Inteiro", price: 12.90, description: "Frango inteiro resfriado", measure_interval: 0.1, min_weight: 1.0, max_weight: 3.0 }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_frangos, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :weight_per_kg
    i.measure_interval = attrs[:measure_interval]
    i.min_weight = attrs[:min_weight]
    i.max_weight = attrs[:max_weight]
    i.available_delivery = true
    i.available_dine_in = false
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Embutidos ---
g_embutidos = CatalogGroup.find_or_create_by!(shop: acougue, name: "Embutidos e Defumados") do |g|
  g.description = "Linguiças, salsichas e defumados artesanais"
  g.priority = 4
  g.active = true
end

[
  { name: "Linguiça Toscana", price: 29.90, description: "Linguiça toscana artesanal temperada", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0, best_seller_tag: true },
  { name: "Linguiça de Frango", price: 24.90, description: "Linguiça de frango com ervas finas", measure_interval: 0.1, min_weight: 0.5, max_weight: 3.0 },
  { name: "Calabresa Defumada", price: 34.90, description: "Calabresa defumada artesanalmente", measure_interval: 0.1, min_weight: 0.3, max_weight: 2.0 },
  { name: "Salsicha Artesanal", price: 22.90, description: "Salsicha tipo viena feita na casa", measure_interval: 0.1, min_weight: 0.3, max_weight: 2.0 },
  { name: "Kit Churrasco Completo", price: 69.90, description: "Picanha 500g + Linguiça Toscana 500g + Fraldinha 500g + Sal Grosso", highlight: true, new_tag: true, item_type: :unit }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_embutidos, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = attrs[:item_type] || :weight_per_kg
    i.measure_interval = attrs[:measure_interval]
    i.min_weight = attrs[:min_weight]
    i.max_weight = attrs[:max_weight]
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = false
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

puts "✅ Açougue Bom Corte criado com #{acougue.catalog_groups.count} grupos"

# =============================================================================
# LOJA 4 - SABOR CASEIRO (Restaurante de Almoço)
# =============================================================================
puts "\n🍛 Criando Sabor Caseiro..."

almoco = Shop.find_or_create_by!(name: "Sabor Caseiro") do |s|
  s.cellphone = "11988880004"
  s.email = "contato@saborcaseiro.com.br"
  s.address = "Rua Augusta, 789 - Consolação, São Paulo - SP"
  s.description = "Comida caseira feita com amor e carinho de vó. Pratos executivos, marmitas e porções generosas. O melhor custo-benefício para o seu almoço!"
  s.approved = true
  s.approved_at = Time.current
end

attach_image(almoco, "https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=800&q=80")

ShopScheduleConfig.find_or_create_by!(shop: almoco) do |c|
  # Restaurante almoço: seg-sex 11h-15h, sab 11h-14h
  c.sunday_active = false;   c.sunday_open = "11:00";    c.sunday_close = "15:00"
  c.monday_active = true;    c.monday_open = "11:00";    c.monday_close = "15:00"
  c.tuesday_active = true;   c.tuesday_open = "11:00";   c.tuesday_close = "15:00"
  c.wednesday_active = true; c.wednesday_open = "11:00";  c.wednesday_close = "15:00"
  c.thursday_active = true;  c.thursday_open = "11:00";   c.thursday_close = "15:00"
  c.friday_active = true;    c.friday_open = "11:00";     c.friday_close = "15:00"
  c.saturday_active = true;  c.saturday_open = "11:00";   c.saturday_close = "14:00"
end

ShopPaymentConfig.find_or_create_by!(shop: almoco) do |c|
  c.cash = true; c.debit = true; c.credit = true; c.manual_pix = true
end

almoco_delivery = ShopDeliveryConfig.find_or_create_by!(shop: almoco) do |c|
  c.delivery_fee_kind = :fixed
  c.amount = 5.0
  c.min_value_free_delivery = 40.0
  c.minimum_order_value = 20.0
end

User.find_or_create_by!(email: "dona@saborcaseiro.com.br") do |u|
  u.name = "Dona Maria"
  u.password = "123456"
  u.role = :owner
  u.shop = almoco
end
User.find_or_create_by!(email: "cozinha@saborcaseiro.com.br") do |u|
  u.name = "Chef Roberta"
  u.password = "123456"
  u.role = :employee
  u.shop = almoco
end
User.find_or_create_by!(email: "motoboy@saborcaseiro.com.br") do |u|
  u.name = "Diego Motoboy"
  u.password = "123456"
  u.role = :delivery_man
  u.shop = almoco
end

# --- Pratos Executivos ---
g_exec = CatalogGroup.find_or_create_by!(shop: almoco, name: "Pratos Executivos") do |g|
  g.description = "Prato principal + arroz, feijão, salada e farofa"
  g.priority = 1
  g.active = true
end
attach_image(g_exec, "https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=600&q=80")

pratos_exec = [
  {
    name: "Bife Acebolado", price: 24.90,
    description: "Bife de alcatra grelhado com cebolas douradas. Acompanha arroz, feijão, salada e farofa",
    best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=600&q=80"
  },
  {
    name: "Frango Grelhado", price: 22.90,
    description: "Filé de frango grelhado com ervas. Acompanha arroz, feijão, salada e farofa",
    image: "https://images.unsplash.com/photo-1532550907401-a500c9a57435?w=600&q=80"
  },
  {
    name: "Peixe do Dia", price: 28.90,
    description: "Filé de tilápia grelhado com molho de limão. Acompanha arroz, purê e salada",
    image: "https://images.unsplash.com/photo-1467003909585-2f8a72700288?w=600&q=80"
  },
  {
    name: "Strogonoff de Frango", price: 23.90,
    description: "Strogonoff cremoso de frango com champignon. Acompanha arroz branco e batata palha",
    best_seller_tag: true, highlight: true,
    image: "https://images.unsplash.com/photo-1555949258-eb67b1ef0ceb?w=600&q=80"
  },
  {
    name: "Feijoada Completa", price: 32.90,
    description: "Feijoada completa com couve, farofa, torresmo, laranja e arroz branco",
    highlight: true,
    image: "https://images.unsplash.com/photo-1547592180-85f173990554?w=600&q=80"
  },
  {
    name: "Escondidinho de Carne Seca", price: 26.90,
    description: "Purê de mandioca gratinado recheado com carne seca desfiada",
    new_tag: true,
    image: "https://images.unsplash.com/photo-1565299585323-38d6b0865b47?w=600&q=80"
  },
  {
    name: "Filé à Parmegiana", price: 29.90,
    description: "Filé empanado com molho de tomate e queijo gratinado. Acompanha arroz e fritas",
    best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1574894709920-11b28e7367e3?w=600&q=80"
  }
]

pratos_exec.each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_exec, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
  attach_image(item, attrs[:image])

  # Extra para pratos executivos
  [
    [ "Porção extra de arroz (+R$3)", 3.00 ],
    [ "Porção extra de feijão (+R$3)", 3.00 ],
    [ "Ovo frito (+R$3)", 3.00 ],
    [ "Farofa extra (+R$2)", 2.00 ],
    [ "Vinagrete (+R$2)", 2.00 ]
  ].each do |name, price|
    CatalogItemExtra.find_or_create_by!(catalog_item: item, name: name) { |e| e.price = price }
  end

  # Proteína: step de troca
  step = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Acompanhamento")
  [ "Arroz + Feijão", "Arroz + Feijão Tropeiro", "Arroz Integral + Feijão" ].each do |opt|
    CatalogItemStepOption.find_or_create_by!(catalog_item_step: step, name: opt)
  end
end

# --- Marmitas ---
g_marmita = CatalogGroup.find_or_create_by!(shop: almoco, name: "Marmitas") do |g|
  g.description = "Marmitas econômicas para o dia a dia"
  g.priority = 2
  g.active = true
end

[
  { name: "Marmita P (300g)", price: 15.90, description: "Arroz, feijão, salada e proteína do dia", promotion_tag: true, price_with_discount: 12.90 },
  { name: "Marmita M (450g)", price: 19.90, description: "Arroz, feijão, salada, farofa e proteína do dia" },
  { name: "Marmita G (600g)", price: 24.90, description: "Arroz, feijão, salada, farofa, vinagrete e proteína do dia" },
  { name: "Marmita Fitness", price: 22.90, description: "Arroz integral, frango grelhado, batata doce, brócolis e ovo cozido", new_tag: true }
].each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_marmita, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.price_with_discount = attrs[:price_with_discount]
    i.item_type = :unit
    i.promotion_tag = attrs[:promotion_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end

  step = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Proteína")
  [ "Bife Acebolado", "Frango Grelhado", "Strogonoff", "Linguiça" ].each do |opt|
    CatalogItemStepOption.find_or_create_by!(catalog_item_step: step, name: opt)
  end
end

# --- Porções ---
g_porcoes = CatalogGroup.find_or_create_by!(shop: almoco, name: "Porções") do |g|
  g.description = "Porções para compartilhar"
  g.priority = 3
  g.active = true
end

[
  { name: "Porção de Torresmo", price: 28.90, description: "Torresmo crocante com limão" },
  { name: "Mandioca Frita", price: 22.90, description: "Mandioca frita crocante com molho verde" },
  { name: "Bolinho de Bacalhau (8 un)", price: 34.90, description: "Bolinhos de bacalhau fritos na hora" },
  { name: "Pastel de Carne (4 un)", price: 18.90, description: "Pastéis de carne moída caseiros" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_porcoes, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Bebidas Almoço ---
g_beb_almoco = CatalogGroup.find_or_create_by!(shop: almoco, name: "Bebidas") do |g|
  g.description = "Sucos naturais e refrigerantes"
  g.priority = 4
  g.active = true
end

[
  { name: "Suco Natural de Laranja 500ml", price: 9.90, description: "Suco natural de laranja espremido na hora" },
  { name: "Suco Natural de Maracujá 500ml", price: 8.90, description: "Suco de maracujá natural" },
  { name: "Suco Natural de Limão 500ml", price: 7.90, description: "Limonada natural" },
  { name: "Refrigerante Lata", price: 5.90, description: "Coca, Guaraná, Fanta ou Sprite" },
  { name: "Água Mineral", price: 3.90, description: "Água mineral 500ml" },
  { name: "Café Coado", price: 4.90, description: "Café coado na hora" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_beb_almoco, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Sobremesas Almoço ---
g_sob_almoco = CatalogGroup.find_or_create_by!(shop: almoco, name: "Sobremesas") do |g|
  g.description = "Doces caseiros para a sobremesa"
  g.priority = 5
  g.active = true
end

[
  { name: "Pudim de Leite", price: 9.90, description: "Pudim de leite condensado caseiro" },
  { name: "Mousse de Maracujá", price: 8.90, description: "Mousse de maracujá cremoso" },
  { name: "Brigadeiro Gourmet", price: 5.90, description: "Brigadeiro gourmet de chocolate belga" },
  { name: "Romeu e Julieta", price: 10.90, description: "Goiabada cascão com queijo minas" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_sob_almoco, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    i.sunday_active = false
    (1..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

puts "✅ Sabor Caseiro criado com #{almoco.catalog_groups.count} grupos"

# =============================================================================
# LOJA 5 - TOKYO SUSHI BAR
# =============================================================================
puts "\n🍣 Criando Tokyo Sushi Bar..."

sushi = Shop.find_or_create_by!(name: "Tokyo Sushi Bar") do |s|
  s.cellphone = "11988880005"
  s.email = "contato@tokyosushi.com.br"
  s.address = "Rua da Liberdade, 321 - Liberdade, São Paulo - SP"
  s.description = "Culinária japonesa autêntica no coração da Liberdade. Sushi, sashimi, temakis e pratos quentes preparados por sushiman com mais de 20 anos de experiência. Peixes frescos diariamente."
  s.approved = true
  s.approved_at = Time.current
end

attach_image(sushi, "https://images.unsplash.com/photo-1579871494447-9811cf80d66c?w=800&q=80")

ShopScheduleConfig.find_or_create_by!(shop: sushi) do |c|
  # Sushi: almoço e jantar, fecha terça
  c.sunday_active = true;    c.sunday_open = "11:30";    c.sunday_close = "22:00"
  c.monday_active = true;    c.monday_open = "11:30";    c.monday_close = "22:30"
  c.tuesday_active = false;  c.tuesday_open = "11:30";   c.tuesday_close = "22:30"
  c.wednesday_active = true; c.wednesday_open = "11:30";  c.wednesday_close = "22:30"
  c.thursday_active = true;  c.thursday_open = "11:30";   c.thursday_close = "22:30"
  c.friday_active = true;    c.friday_open = "11:30";     c.friday_close = "23:30"
  c.saturday_active = true;  c.saturday_open = "11:30";   c.saturday_close = "23:30"
end

ShopPaymentConfig.find_or_create_by!(shop: sushi) do |c|
  c.cash = true; c.debit = true; c.credit = true; c.manual_pix = true
end

sushi_delivery = ShopDeliveryConfig.find_or_create_by!(shop: sushi) do |c|
  c.delivery_fee_kind = :per_neighborhood
  c.amount = 10.0
  c.min_value_free_delivery = 100.0
  c.minimum_order_value = 40.0
end

[ "Liberdade", "Bela Vista", "Aclimação", "Cambuci", "Ipiranga", "Vila Mariana", "Paraíso" ].each_with_index do |bairro, i|
  ShopDeliveryNeighborhood.find_or_create_by!(shop_delivery_config: sushi_delivery, name: bairro) do |n|
    n.amount = [ 5.0, 7.0, 8.0, 9.0, 10.0, 12.0, 8.0 ][i]
    n.min_value_free_delivery = [ 80.0, 90.0, 100.0, 100.0, 120.0, 120.0, 100.0 ][i]
  end
end

User.find_or_create_by!(email: "takashi@tokyosushi.com.br") do |u|
  u.name = "Takashi Yamamoto"
  u.password = "123456"
  u.role = :owner
  u.shop = sushi
end
User.find_or_create_by!(email: "haruki@tokyosushi.com.br") do |u|
  u.name = "Haruki Sushiman"
  u.password = "123456"
  u.role = :employee
  u.shop = sushi
end
User.find_or_create_by!(email: "gerente@tokyosushi.com.br") do |u|
  u.name = "Yuki Gerente"
  u.password = "123456"
  u.role = :manager
  u.shop = sushi
end

# --- Sushis e Sashimis ---
g_sushi = CatalogGroup.find_or_create_by!(shop: sushi, name: "Sushis e Sashimis") do |g|
  g.description = "Peças frescas preparadas na hora"
  g.priority = 1
  g.active = true
end
attach_image(g_sushi, "https://images.unsplash.com/photo-1579871494447-9811cf80d66c?w=600&q=80")

sushi_items = [
  {
    name: "Combo Sushi (20 peças)", price: 59.90,
    description: "10 hossomakis, 5 uramakis e 5 niguiris variados",
    highlight: true, best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1579871494447-9811cf80d66c?w=600&q=80"
  },
  {
    name: "Combo Premium (30 peças)", price: 89.90,
    description: "Seleção premium com salmão, atum, camarão e peixe branco. 10 niguiris, 10 uramakis e 10 hossomakis",
    highlight: true, new_tag: true,
    image: "https://images.unsplash.com/photo-1553621042-f6e147245754?w=600&q=80"
  },
  {
    name: "Sashimi de Salmão (10 fatias)", price: 42.90,
    description: "Fatias grossas de salmão fresco importado",
    best_seller_tag: true,
    image: "https://images.unsplash.com/photo-1534482421-64566f976cfa?w=600&q=80"
  },
  {
    name: "Sashimi de Atum (10 fatias)", price: 48.90,
    description: "Fatias de atum fresco premium",
    image: "https://images.unsplash.com/photo-1617196034796-73dfa7b1fd56?w=600&q=80"
  },
  {
    name: "Niguiri de Salmão (5 un)", price: 28.90,
    description: "Bolinho de arroz com fatia de salmão fresco",
    image: "https://images.unsplash.com/photo-1583623025817-d180a2221d0a?w=600&q=80"
  },
  {
    name: "Hossomaki de Salmão (10 un)", price: 22.90,
    description: "Enrolado fino de salmão com arroz e nori",
    image: "https://images.unsplash.com/photo-1617196034796-73dfa7b1fd56?w=600&q=80"
  }
]

sushi_items.each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_sushi, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
  attach_image(item, attrs[:image])

  CatalogItemExtra.find_or_create_by!(catalog_item: item, name: "Gengibre extra (+R$2)") { |e| e.price = 2.00 }
  CatalogItemExtra.find_or_create_by!(catalog_item: item, name: "Wasabi extra (+R$2)") { |e| e.price = 2.00 }
end

# --- Temakis ---
g_temaki = CatalogGroup.find_or_create_by!(shop: sushi, name: "Temakis") do |g|
  g.description = "Cones crocantes de nori recheados"
  g.priority = 2
  g.active = true
end
attach_image(g_temaki, "https://images.unsplash.com/photo-1617196034796-73dfa7b1fd56?w=600&q=80")

[
  { name: "Temaki de Salmão", price: 26.90, description: "Salmão fresco, cream cheese, cebolinha e gergelim", best_seller_tag: true },
  { name: "Temaki de Atum", price: 28.90, description: "Atum fresco com cebolinha e gergelim" },
  { name: "Temaki Skin", price: 24.90, description: "Pele de salmão crocante com cream cheese" },
  { name: "Temaki Camarão", price: 29.90, description: "Camarão empanado com cream cheese e cebolinha" },
  { name: "Temaki Hot Philadelphia", price: 27.90, description: "Salmão grelhado com cream cheese e cebolinha", highlight: true }
].each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_temaki, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end

  CatalogItemExtra.find_or_create_by!(catalog_item: item, name: "Cream Cheese Extra (+R$4)") { |e| e.price = 4.00 }
end

# --- Hot Rolls ---
g_hot = CatalogGroup.find_or_create_by!(shop: sushi, name: "Hot Rolls") do |g|
  g.description = "Rolinhos empanados e fritos crocantes"
  g.priority = 3
  g.active = true
end

[
  { name: "Hot Roll Philadelphia (8 un)", price: 32.90, description: "Salmão e cream cheese empanado e frito", best_seller_tag: true },
  { name: "Hot Roll Camarão (8 un)", price: 36.90, description: "Camarão e cream cheese empanado" },
  { name: "Hot Roll Skin (8 un)", price: 28.90, description: "Pele de salmão crocante empanada" },
  { name: "Hot Roll Especial (10 un)", price: 42.90, description: "Mix de salmão, camarão e cream cheese", new_tag: true, highlight: true }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_hot, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Pratos Quentes ---
g_quentes = CatalogGroup.find_or_create_by!(shop: sushi, name: "Pratos Quentes") do |g|
  g.description = "Pratos quentes da culinária japonesa"
  g.priority = 4
  g.active = true
end

[
  { name: "Yakisoba Tradicional", price: 38.90, description: "Macarrão frito com legumes, frango e molho shoyu especial", best_seller_tag: true },
  { name: "Yakisoba de Camarão", price: 46.90, description: "Macarrão frito com camarões, legumes e molho especial" },
  { name: "Lamen Tonkotsu", price: 44.90, description: "Caldo de porco cremoso, macarrão artesanal, chashu, ovo e cebolinha", highlight: true, new_tag: true },
  { name: "Guioza (8 un)", price: 28.90, description: "Pastéis japoneses grelhados recheados com carne suína e legumes" },
  { name: "Tempurá Misto", price: 34.90, description: "Mix de legumes e camarão empanados em massa leve e crocante" },
  { name: "Missoshiru", price: 14.90, description: "Sopa tradicional de missô com tofu, wakame e cebolinha" }
].each do |attrs|
  item = CatalogItem.find_or_create_by!(catalog_group: g_quentes, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.highlight = attrs[:highlight] || false
    i.best_seller_tag = attrs[:best_seller_tag] || false
    i.new_tag = attrs[:new_tag] || false
    i.promotion_tag = false
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end

  if attrs[:name].include?("Yakisoba")
    step = CatalogItemStep.find_or_create_by!(catalog_item: item, name: "Proteína")
    [ "Frango", "Carne", "Camarão (+R$8)", "Vegetariano" ].each do |opt|
      CatalogItemStepOption.find_or_create_by!(catalog_item_step: step, name: opt)
    end
  end
end

# --- Bebidas Sushi ---
g_beb_sushi = CatalogGroup.find_or_create_by!(shop: sushi, name: "Bebidas") do |g|
  g.description = "Bebidas japonesas e drinks"
  g.priority = 5
  g.active = true
end

[
  { name: "Saquê Quente (tokkuri)", price: 18.90, description: "Saquê tradicional servido quente" },
  { name: "Saquê Frio 300ml", price: 24.90, description: "Saquê premium gelado" },
  { name: "Cerveja Asahi 600ml", price: 22.90, description: "Cerveja japonesa premium" },
  { name: "Chá Verde", price: 8.90, description: "Chá verde japonês quente" },
  { name: "Refrigerante Lata", price: 6.90, description: "Coca-Cola, Guaraná ou Sprite" },
  { name: "Água de Coco 500ml", price: 9.90, description: "Água de coco natural" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_beb_sushi, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

# --- Sobremesas Sushi ---
g_sob_sushi = CatalogGroup.find_or_create_by!(shop: sushi, name: "Sobremesas") do |g|
  g.description = "Doces orientais"
  g.priority = 6
  g.active = true
end

[
  { name: "Mochi de Morango (3 un)", price: 18.90, description: "Bolinho de arroz glutinoso recheado com sorvete de morango" },
  { name: "Tempurá de Sorvete", price: 22.90, description: "Sorvete de baunilha empanado e frito com calda de chocolate" },
  { name: "Banana Harumaki (4 un)", price: 16.90, description: "Rolinho de banana com chocolate, empanado e frito" }
].each do |attrs|
  CatalogItem.find_or_create_by!(catalog_group: g_sob_sushi, name: attrs[:name]) do |i|
    i.description = attrs[:description]
    i.price = attrs[:price]
    i.item_type = :unit
    i.available_delivery = true
    i.available_dine_in = true
    i.active = true
    (0..6).each { |d| i.send("#{%w[sunday monday tuesday wednesday thursday friday saturday][d]}_active=", true) }
  end
end

puts "✅ Tokyo Sushi Bar criado com #{sushi.catalog_groups.count} grupos"

# =============================================================================
# SHOP BILLING CONFIGS
# =============================================================================
puts "\n💳 Criando billing configs..."

[
  { shop: pizzaria, document: "12345678000190", billing_email: "financeiro@dongiuseppe.com.br" },
  { shop: burger,   document: "98765432000155", billing_email: "financeiro@burgerhouse.com.br" },
  { shop: acougue,  document: "11222333000181", billing_email: "financeiro@acougue.com.br" }
].each do |entry|
  ShopBillingConfig.find_or_create_by!(shop: entry[:shop]) do |c|
    c.document = entry[:document]
    c.billing_email = entry[:billing_email]
    c.billing_active = true
  end
end

puts "✅ Billing configs criadas"

# =============================================================================
# PEDIDOS DE DEMONSTRAÇÃO
# =============================================================================
# Estratégia de faturamento por loja (tiers do billing):
#   Pizzaria Don Giuseppe → ~R$ 14.400/mês → tier_129 (R$ 8k–20k)
#   Burger House          → ~R$  5.200/mês → tier_79  (R$ 3k–8k)
#   Açougue Bom Corte     → ~R$ 31.000/mês → tier_199 (R$ 20k–50k)
#
# Status das cobranças de março/2026 (vencimento: 07/04/2026, hoje: 09/04/2026):
#   Pizzaria → OVERDUE  (inadimplente)
#   Burger   → PENDING  (em aberto)
#   Açougue  → PAID     (em dia)
# =============================================================================
puts "\n📦 Criando pedidos de demonstração (pode levar alguns minutos)..."

demo_months = [
  { year: 2025, month: 10 },
  { year: 2025, month: 11 },
  { year: 2025, month: 12 },
  { year: 2026, month: 1  },
  { year: 2026, month: 2  },
  { year: 2026, month: 3  }
]

pizzaria_items = CatalogItem.joins(:catalog_group)
                            .where(catalog_groups: { shop_id: pizzaria.id }, item_type: :unit, active: true)
                            .to_a
burger_items   = CatalogItem.joins(:catalog_group)
                            .where(catalog_groups: { shop_id: burger.id },   item_type: :unit, active: true)
                            .to_a
acougue_items  = CatalogItem.joins(:catalog_group)
                            .where(catalog_groups: { shop_id: acougue.id },  item_type: :unit, active: true)
                            .to_a

# [shop, unit_items, pedidos_por_mês, total_médio_por_pedido]
demo_config = [
  { shop: pizzaria, items: pizzaria_items, orders_per_month: 180, avg_total: 80.0  },
  { shop: burger,   items: burger_items,   orders_per_month:  90, avg_total: 58.0  },
  { shop: acougue,  items: acougue_items,  orders_per_month:  50, avg_total: 620.0 }
]

ruas = [
  "Rua das Flores", "Rua São Paulo", "Av. Brasil", "Rua XV de Novembro",
  "Rua dos Pinheiros", "Av. Rebouças", "Rua Augusta", "Rua Oscar Freire"
]

demo_config.each do |config|
  shop  = config[:shop]
  items = config[:items]
  next if items.empty?

  puts "  🏪 #{shop.name} — #{demo_months.size} meses × #{config[:orders_per_month]} pedidos..."

  neighborhoods = ShopDeliveryNeighborhood
                    .joins(:shop_delivery_config)
                    .where(shop_delivery_configs: { shop_id: shop.id })
                    .to_a

  demo_months.each do |period|
    year  = period[:year]
    month = period[:month]

    start_date = Date.new(year, month, 1)
    end_date   = start_date.end_of_month
    day_range  = (end_date - start_date).to_i

    config[:orders_per_month].times do
      customer     = customers.sample
      selected     = items.sample(rand(1..3))
      variation    = rand(0.75..1.25)
      total_items  = (config[:avg_total] * variation).round(2)
      withdrawal   = [ true, false, false, false ].sample
      delivery_fee = withdrawal ? 0.0 : [ 5.0, 7.90, 8.0, 10.0 ].sample
      total_price  = total_items + delivery_fee

      random_day  = start_date + rand(0..day_range)
      random_time = random_day.to_time + rand(32_400..79_200)

      order = Order.create!(
        shop:              shop,
        customer:          customer,
        customer_name:     customer.name,
        customer_phone:    customer.cellphone,
        status:            :delivered,
        payment_method:    [ :cash, :debit, :credit, :manual_pix ].sample,
        total_items_price: total_items,
        delivery_fee:      delivery_fee,
        total_price:       total_price,
        withdrawal:        withdrawal,
        created_at:        random_time
      )

      paid_offset = rand(1800..5400)
      order.update_columns(
        delivered_at: random_time + paid_offset,
        paid_at:      random_time + paid_offset
      )

      selected.each do |catalog_item|
        qty = rand(1..2)
        OrderItem.create!(
          order:               order,
          catalog_item:        catalog_item,
          name:                catalog_item.name,
          item_type:           :unit,
          quantity:            qty,
          price:               catalog_item.price,
          price_with_discount: catalog_item.price_with_discount,
          total_price:         (catalog_item.price_with_discount || catalog_item.price) * qty
        )
      end

      unless withdrawal
        neighborhood = neighborhoods.sample
        OrderAddress.create!(
          order:                      order,
          address:                    "#{ruas.sample}, #{rand(1..999)}",
          neighborhood:               neighborhood&.name || "Centro",
          shop_delivery_neighborhood: neighborhood,
          complement:                 [ "Apto #{rand(1..500)}", "Casa", nil ].sample,
          reference:                  [ "Próximo ao mercado", "Em frente à farmácia", nil ].sample
        )
      end
    end
  end
end

# Pedidos recentes em andamento (abril/2026) para mostrar movimento ao vivo
puts "  📬 Adicionando pedidos em andamento (abril/2026)..."

[ [ pizzaria, pizzaria_items ], [ burger, burger_items ] ].each do |shop, items|
  next if items.empty?

  neighborhoods = ShopDeliveryNeighborhood
                    .joins(:shop_delivery_config)
                    .where(shop_delivery_configs: { shop_id: shop.id })
                    .to_a

  15.times do
    customer     = customers.sample
    selected     = items.sample(rand(1..3))
    total_items  = selected.sum(&:price)
    withdrawal   = [ true, false, false ].sample
    delivery_fee = withdrawal ? 0.0 : [ 5.0, 7.90 ].sample
    total_price  = total_items + delivery_fee
    random_time  = (Date.new(2026, 4, 1) + rand(0..8)).to_time + rand(32_400..79_200)

    live_statuses = withdrawal \
      ? [ :received, :accepted, :in_preparation, :ready ] \
      : [ :received, :accepted, :in_preparation, :ready, :left_for_delivery ]

    order = Order.create!(
      shop:              shop,
      customer:          customer,
      customer_name:     customer.name,
      customer_phone:    customer.cellphone,
      status:            live_statuses.sample,
      payment_method:    [ :cash, :debit, :credit, :manual_pix ].sample,
      total_items_price: total_items,
      delivery_fee:      delivery_fee,
      total_price:       total_price,
      withdrawal:        withdrawal,
      created_at:        random_time
    )

    selected.each do |catalog_item|
      OrderItem.create!(
        order:               order,
        catalog_item:        catalog_item,
        name:                catalog_item.name,
        item_type:           :unit,
        quantity:            1,
        price:               catalog_item.price,
        price_with_discount: catalog_item.price_with_discount,
        total_price:         catalog_item.price_with_discount || catalog_item.price
      )
    end

    unless withdrawal
      neighborhood = neighborhoods.sample
      OrderAddress.create!(
        order:                      order,
        address:                    "#{ruas.sample}, #{rand(1..999)}",
        neighborhood:               neighborhood&.name || "Centro",
        shop_delivery_neighborhood: neighborhood,
        complement:                 nil,
        reference:                  nil
      )
    end
  end
end

puts "✅ #{Order.count} pedidos criados"

# =============================================================================
# COBRANÇAS MENSAIS
# =============================================================================
puts "\n💳 Gerando cobranças mensais..."

demo_months.each do |period|
  year     = period[:year]
  month    = period[:month]
  due_date = Date.new(year, month, 1).next_month.change(day: 7)

  [ pizzaria, burger, acougue ].each do |shop|
    next if MonthlyCharge.exists?(shop: shop, reference_year: year, reference_month: month)

    start_dt = Date.new(year, month, 1).beginning_of_day
    end_dt   = start_dt.end_of_month.end_of_day

    revenue = shop.orders
                  .where(paid_at: start_dt..end_dt)
                  .where.not(status: :cancelled)
                  .sum(:total_price)

    tier_info = MonthlyCharge.calculate_tier_and_amount(revenue)

    status = if tier_info[:amount].zero?
      :paid
    elsif shop == pizzaria && year == 2026 && month == 3
      :overdue   # venceu 07/04, hoje 09/04 → inadimplente
    elsif shop == burger && year == 2026 && month == 3
      :pending   # ainda em aberto
    else
      :paid
    end

    paid_at = status == :paid ? due_date - rand(1..5).days : nil

    charge = MonthlyCharge.create!(
      shop:            shop,
      reference_year:  year,
      reference_month: month,
      monthly_revenue: revenue,
      billing_tier:    tier_info[:tier],
      charge_amount:   tier_info[:amount],
      due_date:        due_date,
      status:          status,
      paid_at:         paid_at
    )

    puts "    #{shop.name.ljust(25)} #{month.to_s.rjust(2, '0')}/#{year} | " \
         "#{charge.billing_tier.ljust(8)} | R$ #{tier_info[:amount].to_s.rjust(3)} | " \
         "#{status} (faturamento: R$ #{revenue.to_f.round(2)})"
  end
end

puts "✅ #{MonthlyCharge.count} cobranças geradas"

# =============================================================================
# CAIXAS REGISTRADORAS
# =============================================================================
puts "\n💰 Criando caixas registradoras..."

[ pizzaria, burger, acougue ].each do |shop|
  cr = CashRegister.find_or_create_by!(shop: shop, closed_at: nil) do |c|
    c.opened_at = Time.current.beginning_of_day + 8.hours
  end

  CashRegisterTransaction.find_or_create_by!(cash_register: cr, kind: :opening) do |t|
    t.amount      = [ 100.0, 200.0, 150.0, 300.0 ].sample
    t.description = "Abertura de caixa"
  end
end

puts "✅ Caixas registradoras criadas"

# =============================================================================
# RESUMO FINAL
# =============================================================================
puts "\n" + "=" * 70
puts "🎉 SEED CONCLUÍDO COM SUCESSO!"
puts "=" * 70
puts ""
puts "📊 Resumo:"
puts "  👤 SuperAdmin: admin@versa.com / versa@123"
puts "  👥 Clientes: #{Customer.count} (senha padrão: 123456)"
puts ""
puts "  🏪 Lojas de demonstração:"
[ pizzaria, burger, acougue ].each do |s|
  groups  = s.catalog_groups.count
  items   = CatalogItem.joins(:catalog_group).where(catalog_groups: { shop_id: s.id }).count
  orders  = s.orders.count
  charges = MonthlyCharge.where(shop: s).count
  puts "    ┌─ #{s.name}"
  puts "    │  📦 #{orders} pedidos | 💳 #{charges} cobranças | 🗂 #{groups} grupos | 🍽 #{items} itens"
  s.users.each do |u|
    puts "    │  👤 #{u.role}: #{u.email} / 123456"
  end
  puts "    └─────────────────────────────────"
end
puts ""
puts "  💳 Cobranças por status:"
puts "     Pagas:    #{MonthlyCharge.paid.count}"
puts "     Pendente: #{MonthlyCharge.pending.count}"
puts "     Vencidas: #{MonthlyCharge.overdue.count}"
puts "  📦 Pedidos total: #{Order.count}"
puts "  💰 Caixas abertos: #{CashRegister.where(closed_at: nil).count}"
puts ""
puts "=" * 70
