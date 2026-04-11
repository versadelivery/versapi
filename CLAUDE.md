# Versa API

## Stack

- **Ruby on Rails 8.0.1** (API mode)
- **Ruby 3.3.5**
- **PostgreSQL 17**
- **Redis 7**
- **Sidekiq** para background jobs
- **Action Cable** para WebSockets (Redis adapter)
- **Interactor** gem para service objects
- **jsonapi-serializer** para responses
- **RSpec** para testes

## Como Rodar

```bash
mise run setup    # bundle install, db:create, db:migrate, db:seed
mise run server   # rails server (porta 3001)
mise run test     # bundle exec rspec
mise run console  # rails console
mise run migrate  # db:migrate
mise run rollback # db:rollback
```

## Estrutura de Pastas

```
app/
├── channels/       # WebSocket channels (ActionCable)
├── controllers/    # API controllers (ActionController::API)
├── jobs/           # Background jobs (Sidekiq)
├── mailers/        # Email mailers
├── models/         # ActiveRecord models
├── serializers/    # JSONAPI serializers
├── services/       # Interactors e Organizers por domínio
│   ├── auth/
│   ├── orders/
│   │   ├── interactors/
│   │   └── organizers/
│   ├── shops/
│   ├── customers/
│   ├── billing/
│   └── ...
└── views/          # Templates de email
```

## Convenções de Naming

| Elemento | Convenção | Exemplo |
|----------|-----------|---------|
| Models | Singular PascalCase | `Shop`, `CatalogItem` |
| Controllers | Plural + `Controller` | `OrdersController` |
| Serializers | Singular + `Serializer` | `OrderSerializer` |
| Interactors | `Domain::Interactors::Action` | `Orders::Interactors::Create` |
| Organizers | `Domain::Organizers::Action` | `Shops::Organizers::Create` |
| Jobs | `Domain::ActionJob` | `Billing::GenerateMonthlyChargesJob` |
| Channels | Singular + `Channel` | `OrderAdminChannel` |
| Factories | Plural snake_case | `shops.rb`, `users.rb` |
| Métodos | snake_case | `create_order`, `find_verified_actor` |
| Scopes | Descritivo lowercase | `active_only`, `delinquent` |
| Enums | snake_case symbols | `received`, `in_preparation` |

## Padrões de Código

### Controllers

- Herdam de `ApplicationController` (admin/shop) ou `CustomersController` (cliente)
- Delegam lógica para Interactors/Organizers
- Strong params em métodos `private`
- Autenticação via concerns (`UserAuthenticatable`, `CustomerAuthenticatable`)

```ruby
def create
  result = Orders::Organizers::Create.call(params: order_params, shop: @current_shop)
  if result.success?
    render json: OrderSerializer.new(result.order), status: :created
  else
    render json: { error: result.error }, status: :unprocessable_entity
  end
end
```

### Services — Interactor Pattern

**Organizer** (orquestra múltiplos interactors):

```ruby
module Orders
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Orders::Interactors::FindShop,
        Orders::Interactors::Create,
        Orders::Interactors::CreateItems,
        Orders::Interactors::CalculateTotal
      )
    end
  end
end
```

**Interactor** (responsabilidade única):

```ruby
module Orders
  module Interactors
    class Create
      include Interactor

      delegate :order_params, :shop, to: :context

      def call
        context.order = shop.orders.create!(order_params)
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
```

### Models

- Validações, associations, enums, scopes, callbacks
- `has_secure_password` para autenticação
- `friendly_id` para slugs
- `paranoia` para soft deletes
- `accepts_nested_attributes_for` quando necessário

```ruby
class Order < ApplicationRecord
  belongs_to :shop
  belongs_to :customer
  has_many :order_items, dependent: :destroy

  enum :status, { received: 0, accepted: 1, in_preparation: 2, ready: 3, delivering: 4, delivered: 5, cancelled: 6 }

  scope :active, -> { where.not(status: :cancelled) }

  after_update :broadcast_update
end
```

### Serializers

```ruby
class OrderSerializer < ApplicationSerializer
  attributes :id, :status, :total, :created_at

  attribute :items do |object|
    OrderItemSerializer.new(object.order_items).serializable_hash[:data]
  end

  attribute :customer do |object|
    CustomerSerializer.new(object.customer)
  end
end
```

Variantes de serializer: `ReducedShopSerializer`, `ShopListSerializer`, `OrderWithoutItemsSerializer`

### Testes — RSpec

```ruby
RSpec.describe Shop, type: :model do
  describe 'validations' do
    subject { build(:shop) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name) }
  end

  describe 'associations' do
    it { should have_many(:users).dependent(:destroy) }
  end
end
```

- Factories com **FactoryBot** + **FFaker**
- Matchers com **shoulda-matchers**
- Coverage mínimo: **90% geral**, **80% por arquivo**
- `build` para testes de validação, `create` para persistência

### Background Jobs

```ruby
module Billing
  class GenerateMonthlyChargesJob < ApplicationJob
    queue_as :billing

    def perform(year:, month:)
      Shop.active_billing.find_each do |shop|
        GenerateShopChargeJob.perform_later(shop.id, year, month)
      end
    end
  end
end
```

### WebSocket Channels

```ruby
class OrderAdminChannel < ApplicationCable::Channel
  def subscribed
    stream_from "order_admin_#{current_actor.shop_id}"
  end
end
```

Broadcast via model callbacks: `ActionCable.server.broadcast(channel, data)`

## Linting

- **RuboCop** com `rubocop-rails-omakase` (estilo Rails padrão)
- **Brakeman** para security scanning

## Regras

- Toda lógica de negócio vai em **Interactors**, nunca em controllers ou models
- Controllers apenas recebem params, chamam service e retornam JSON
- Models definem associations, validations, enums e scopes — sem lógica complexa
- Sempre criar **factory** e **testes** para novas features
- Usar `context.fail!(error:)` para erros em interactors, nunca raise direto
