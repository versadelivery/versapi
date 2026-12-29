# VersAPI

**Plataforma de Delivery e Gerenciamento de Restaurantes**

VersAPI é uma API RESTful moderna construída com Ruby on Rails 8.0.1, projetada para gerenciar operações completas de delivery de alimentos, desde o cadastro de estabelecimentos até a entrega final ao cliente.

---

## Índice

- [Visão Geral](#visão-geral)
- [Arquitetura](#arquitetura)
- [Diagrama de Banco de Dados](#diagrama-de-banco-de-dados)
- [Requisitos](#requisitos)
- [Instalação](#instalação)
- [Configuração](#configuração)
- [Endpoints da API](#endpoints-da-api)
- [WebSocket (Real-time)](#websocket-real-time)
- [Estrutura do Projeto](#estrutura-do-projeto)
- [Testes](#testes)
- [Deploy](#deploy)

---

## Visão Geral

### Funcionalidades Principais

| Módulo | Descrição |
|--------|-----------|
| **Gestão de Lojas** | Cadastro, configuração e gerenciamento de estabelecimentos |
| **Catálogo** | Grupos, itens, extras, métodos de preparo e customizações |
| **Pedidos** | Ciclo completo: recebimento → preparo → entrega |
| **Pagamentos** | Dinheiro, Débito, Crédito e PIX manual |
| **Delivery** | Zonas de entrega, taxas configuráveis por bairro |
| **Caixa (PDV)** | Abertura/fechamento de caixa com registro de transações |
| **Real-time** | Atualizações via WebSocket para pedidos |
| **Autenticação** | JWT para usuários administrativos e clientes |

### Stack Tecnológica

```
Ruby 3.3.5 | Rails 8.0.1 | PostgreSQL 17 | Redis 7
```

---

## Arquitetura

### Diagrama de Arquitetura Geral

```mermaid
flowchart TB
    subgraph Clients["Clientes"]
        MobileApp["📱 App Mobile\n(Cliente)"]
        AdminPanel["💻 Painel Admin\n(Loja)"]
        POS["🖥️ PDV\n(Caixa)"]
    end

    subgraph LoadBalancer["Load Balancer"]
        Thruster["Thruster\n(HTTP/HTTPS Proxy)"]
    end

    subgraph API["VersAPI (Rails 8.0.1)"]
        direction TB

        subgraph Controllers["Controllers"]
            AuthC["Sessions"]
            ShopsC["Shops"]
            CatalogC["Catalog"]
            OrdersC["Orders"]
            CashC["CashRegisters"]
            ConfigC["Configs"]
        end

        subgraph Services["Services (Interactor Pattern)"]
            Organizers["Organizers"]
            Interactors["Interactors"]
        end

        subgraph Auth["Autenticação"]
            JWT["JWT Tokens"]
            UserAuth["UserAuthenticatable"]
            CustomerAuth["CustomerAuthenticatable"]
        end
    end

    subgraph WebSocket["WebSocket (AnyCable)"]
        OrderChannel["OrderChannel"]
        OrderAdminChannel["OrderAdminChannel"]
        CustomerOrdersChannel["CustomerOrdersChannel"]
    end

    subgraph Database["Banco de Dados"]
        PostgreSQL[(PostgreSQL)]
        SolidQueue["Solid Queue\n(Jobs)"]
        SolidCache["Solid Cache\n(Cache)"]
        SolidCable["Solid Cable\n(WebSocket)"]
    end

    subgraph Cache["Cache & PubSub"]
        Redis[(Redis)]
    end

    MobileApp --> Thruster
    AdminPanel --> Thruster
    POS --> Thruster

    Thruster --> API
    Thruster --> WebSocket

    Controllers --> Services
    Services --> PostgreSQL

    API --> JWT
    JWT --> UserAuth
    JWT --> CustomerAuth

    WebSocket --> Redis
    WebSocket --> SolidCable

    PostgreSQL --> SolidQueue
    PostgreSQL --> SolidCache
    PostgreSQL --> SolidCable
```

### Padrão Service Object (Interactor)

```mermaid
flowchart LR
    subgraph Controller
        Request["Request"]
    end

    subgraph Organizer["Organizer"]
        O["Orders::Organizers::Create"]
    end

    subgraph Interactors["Interactors (Pipeline)"]
        I1["FindShop"]
        I2["Create"]
        I3["CreateAddress"]
        I4["CreateItems"]
        I5["CalculateItemsTotal"]
        I6["CalculateDeliveryFee"]
        I7["CalculateOrderTotal"]
    end

    subgraph Response
        Success["✅ Success + Order"]
        Failure["❌ Failure + Error"]
    end

    Request --> O
    O --> I1
    I1 --> I2
    I2 --> I3
    I3 --> I4
    I4 --> I5
    I5 --> I6
    I6 --> I7
    I7 --> Success
    I1 -.-> Failure
    I2 -.-> Failure
    I3 -.-> Failure
```

### Fluxo de Autenticação

```mermaid
sequenceDiagram
    participant Client as Cliente
    participant API as VersAPI
    participant JWT as JWT Service
    participant DB as Database

    Note over Client,DB: Login
    Client->>API: POST /login {email, password}
    API->>DB: Find User by email
    DB-->>API: User
    API->>API: Verify password (bcrypt)
    API->>JWT: Encode token {user_id, exp}
    JWT-->>API: JWT Token
    API-->>Client: {token, user}

    Note over Client,DB: Request Autenticada
    Client->>API: GET /orders (Authorization: Bearer token)
    API->>JWT: Decode token
    JWT-->>API: {user_id}
    API->>DB: Find User by id
    DB-->>API: User + Shop
    API->>DB: Query orders for shop
    DB-->>API: Orders
    API-->>Client: {orders}
```

---

## Diagrama de Banco de Dados

### Modelo Entidade-Relacionamento (ERD)

```mermaid
erDiagram
    SHOPS ||--o{ USERS : "has many"
    SHOPS ||--o{ CATALOG_GROUPS : "has many"
    SHOPS ||--o{ ORDERS : "has many"
    SHOPS ||--o{ CASH_REGISTERS : "has many"
    SHOPS ||--|| SHOP_DELIVERY_CONFIG : "has one"
    SHOPS ||--|| SHOP_PAYMENT_CONFIG : "has one"
    SHOPS ||--|| SHOP_SCHEDULE_CONFIG : "has one"

    SHOP_DELIVERY_CONFIG ||--o{ SHOP_DELIVERY_NEIGHBORHOODS : "has many"

    CATALOG_GROUPS ||--o{ CATALOG_ITEMS : "has many"
    CATALOG_ITEMS ||--o{ CATALOG_ITEM_EXTRAS : "has many"
    CATALOG_ITEMS ||--o{ CATALOG_ITEM_PREPARE_METHODS : "has many"
    CATALOG_ITEMS ||--o{ CATALOG_ITEM_STEPS : "has many"
    CATALOG_ITEM_STEPS ||--o{ CATALOG_ITEM_STEP_OPTIONS : "has many"

    CUSTOMERS ||--o{ ORDERS : "has many"
    ORDERS ||--|| ORDER_ADDRESS : "has one"
    ORDERS ||--o{ ORDER_ITEMS : "has many"
    ORDERS ||--o| CASH_REGISTER_TRANSACTION : "has one"

    ORDER_ITEMS ||--o{ ORDER_ITEM_EXTRAS : "has many"
    ORDER_ITEMS ||--o{ ORDER_ITEM_PREPARE_METHODS : "has many"
    ORDER_ITEMS ||--o{ ORDER_ITEM_STEPS : "has many"

    CASH_REGISTERS ||--o{ CASH_REGISTER_TRANSACTIONS : "has many"

    SHOPS {
        bigint id PK
        string name UK
        string cellphone UK
        string slug UK
        string address
        text description
        datetime created_at
        datetime updated_at
    }

    USERS {
        bigint id PK
        string name
        string email UK
        string password_digest
        enum role "owner|manager|employee|delivery_man"
        bigint shop_id FK
    }

    CUSTOMERS {
        bigint id PK
        string name
        string email UK
        string cellphone UK
        string password_digest
    }

    CATALOG_GROUPS {
        bigint id PK
        string name
        text description
        integer priority
        bigint shop_id FK
    }

    CATALOG_ITEMS {
        bigint id PK
        string name
        text description
        enum item_type
        float price
        float price_with_discount
        float measure_interval
        float min_weight
        float max_weight
        integer priority
        bigint catalog_group_id FK
    }

    CATALOG_ITEM_EXTRAS {
        bigint id PK
        string name
        decimal price
        bigint catalog_item_id FK
    }

    CATALOG_ITEM_PREPARE_METHODS {
        bigint id PK
        string name
        bigint catalog_item_id FK
    }

    CATALOG_ITEM_STEPS {
        bigint id PK
        string name
        bigint catalog_item_id FK
    }

    CATALOG_ITEM_STEP_OPTIONS {
        bigint id PK
        string name
        bigint catalog_item_step_id FK
    }

    ORDERS {
        bigint id PK
        bigint customer_id FK
        bigint shop_id FK
        enum status "received|accepted|in_analysis|in_preparation|ready|left_for_delivery|delivered|cancelled"
        enum payment_method "cash|debit|credit|manual_pix"
        decimal total_price
        decimal total_items_price
        decimal delivery_fee
        boolean withdrawal
        datetime paid_at
        string delivery_person
        enum cancellation_reason_type
        datetime deleted_at
    }

    ORDER_ADDRESS {
        bigint id PK
        bigint order_id FK
        string address
        string neighborhood
        string complement
        string reference
        bigint shop_delivery_neighborhood_id FK
    }

    ORDER_ITEMS {
        bigint id PK
        bigint order_id FK
        bigint catalog_item_id FK
        string name
        integer quantity
        decimal price
        decimal price_with_discount
        decimal total_price
        enum item_type
        text observation
    }

    SHOP_DELIVERY_CONFIG {
        bigint id PK
        bigint shop_id FK
        enum delivery_fee_kind
        float amount
        float min_value_free_delivery
        decimal latitude
        decimal longitude
        string location_address
        decimal max_delivery_distance_km
    }

    SHOP_DELIVERY_NEIGHBORHOODS {
        bigint id PK
        bigint shop_delivery_config_id FK
        string name
        float amount
        float min_value_free_delivery
    }

    SHOP_DELIVERY_DISTANCE_TIERS {
        bigint id PK
        bigint shop_delivery_config_id FK
        decimal min_km
        decimal max_km
        decimal amount
    }

    SHOP_PAYMENT_CONFIG {
        bigint id PK
        bigint shop_id FK
        boolean cash
        boolean debit
        boolean credit
        boolean manual_pix
    }

    SHOP_SCHEDULE_CONFIG {
        bigint id PK
        bigint shop_id FK
        boolean sunday_active
        time sunday_open
        time sunday_close
        boolean monday_active
        time monday_open
        time monday_close
        boolean tuesday_active
        time tuesday_open
        time tuesday_close
        boolean wednesday_active
        time wednesday_open
        time wednesday_close
        boolean thursday_active
        time thursday_open
        time thursday_close
        boolean friday_active
        time friday_open
        time friday_close
        boolean saturday_active
        time saturday_open
        time saturday_close
    }

    CASH_REGISTERS {
        bigint id PK
        bigint shop_id FK
        datetime opened_at
        datetime closed_at
    }

    CASH_REGISTER_TRANSACTIONS {
        bigint id PK
        bigint cash_register_id FK
        enum kind
        decimal amount
        string description
    }
```

---

## Ciclo de Vida do Pedido

```mermaid
stateDiagram-v2
    [*] --> received: Cliente faz pedido

    received --> accepted: Loja aceita
    received --> cancelled: Loja/Cliente cancela

    accepted --> in_analysis: Em análise
    accepted --> cancelled: Cancelado

    in_analysis --> in_preparation: Inicia preparo
    in_analysis --> cancelled: Cancelado

    in_preparation --> ready: Pronto
    in_preparation --> cancelled: Cancelado

    ready --> left_for_delivery: Saiu para entrega
    ready --> delivered: Cliente retira (withdrawal)
    ready --> cancelled: Cancelado

    left_for_delivery --> delivered: Entregue
    left_for_delivery --> cancelled: Cancelado

    delivered --> [*]
    cancelled --> [*]

    note right of cancelled
        Motivos:
        - client_requested
        - payment_rejected
        - out_of_stock
        - delivery_unavailable
        - other
    end note
```

---

## Requisitos

- **Ruby** 3.3.5
- **PostgreSQL** 17
- **Redis** 7
- **Node.js** 22 (para assets, se necessário)

### Gerenciador de Versões (Recomendado)

O projeto usa [mise](https://mise.jdx.dev/) para gerenciar versões:

```toml
# .mise.toml
[tools]
ruby = "3.3.5"
node = "22"
postgres = "17"
redis = "7"
```

---

## Instalação

```bash
# Clone o repositório
git clone https://github.com/versadelivery/versapi.git
cd versapi

# Instale as dependências
bundle install

# Configure o banco de dados
rails db:create
rails db:migrate
rails db:seed  # Opcional: dados de exemplo

# Inicie o servidor de desenvolvimento
bin/dev
```

---

## Configuração

### Variáveis de Ambiente

Crie um arquivo `.env` na raiz do projeto:

```env
# Database
DATABASE_URL=postgres://user:password@localhost:5432/versapi_development

# JWT
JWT_SECRET_KEY=your-secret-key-here

# Redis
REDIS_URL=redis://localhost:6379/1

# Rails
RAILS_ENV=development
SECRET_KEY_BASE=your-secret-key-base
```

### Timezone

A aplicação está configurada para o timezone `America/Sao_Paulo`.

---

## Endpoints da API

### Autenticação

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `POST` | `/login` | Login de usuário (admin/loja) |
| `POST` | `/customers/register` | Registro de cliente |
| `POST` | `/customers/login` | Login de cliente |

### Lojas

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `POST` | `/shops` | Criar loja |
| `GET` | `/shops` | Visualizar loja atual |
| `PUT` | `/shops` | Atualizar loja |
| `GET` | `/shops/status` | Status (aberto/fechado) |

### Catálogo

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `GET` | `/catalog_groups` | Listar grupos |
| `POST` | `/catalog_groups` | Criar grupo |
| `GET` | `/catalog_groups/:id` | Visualizar grupo |
| `PUT` | `/catalog_groups/:id` | Atualizar grupo |
| `DELETE` | `/catalog_groups/:id` | Remover grupo |
| `POST` | `/catalog_items` | Criar item |
| `GET` | `/catalog_items/:id` | Visualizar item |
| `PUT` | `/catalog_items/:id` | Atualizar item |
| `DELETE` | `/catalog_items/:id` | Remover item |

### Pedidos

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `POST` | `/orders` | Criar pedido |
| `GET` | `/orders` | Listar pedidos da loja |
| `GET` | `/orders/:id` | Visualizar pedido |
| `PUT` | `/orders/:id` | Atualizar pedido (status, pagamento) |

### Clientes (Namespace /customers)

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `GET` | `/customers/shops` | Listar lojas disponíveis |
| `GET` | `/customers/shops/:slug` | Visualizar loja por slug |
| `POST` | `/customers/orders` | Criar pedido como cliente |
| `GET` | `/customers/orders` | Meus pedidos |

### Configurações da Loja

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `GET/PUT` | `/shop_delivery_configs` | Configuração de delivery |
| `GET/PUT` | `/shop_payment_configs` | Métodos de pagamento |
| `GET/PUT` | `/shop_schedule_configs` | Horários de funcionamento |
| `POST` | `/shop_delivery_neighborhoods` | Adicionar bairro de entrega |
| `PUT` | `/shop_delivery_neighborhoods/:id` | Atualizar bairro |
| `DELETE` | `/shop_delivery_neighborhoods/:id` | Remover bairro |

### Entrega por Quilometragem

Endpoints públicos usados pelo checkout quando a loja usa `delivery_fee_kind: per_km`.
As faixas são semiabertas — `[min_km, max_km)` — então uma distância igual ao limite
pertence sempre à faixa seguinte.

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `GET` | `/geocoding/autocomplete?shop_id=&q=` | Sugestões de endereço (proxy do provider) |
| `GET` | `/geocoding/reverse?shop_id=&latitude=&longitude=` | Endereço a partir do pin |
| `POST` | `/delivery_quotes` | Prévia de distância, faixa e taxa |

A chave do provider de geocoding/roteamento fica apenas no backend (`GEOAPIFY_API_KEY`).
`GEO_PROVIDER=osm` troca para Photon/Nominatim/OSRM, que não exigem chave e servem
para desenvolvimento. A prévia do `/delivery_quotes` é informativa: a taxa gravada no
pedido é sempre recalculada em `Orders::Interactors::ValidateDeliveryArea`.

Se a rota falhar, a distância é estimada pela linha reta × 1,3 (`estimated: true` na prévia) e o
pedido segue. A estimativa não vai para o cache. Em produção, sem `GEOAPIFY_API_KEY` nem `OSRM_URL`,
a API usa o OSRM público, que não garante disponibilidade para uso comercial: configure um dos dois.

Cada faixa pode ter o próprio frete grátis (`min_value_free_delivery`); vazia, segue o valor geral da loja.
O checkout pode enviar `expected_delivery_fee` no pedido: se a taxa do servidor for outra, a resposta é
422 com `code: "DELIVERY_FEE_CHANGED"` e o pedido não é criado.

### Caixa (PDV)

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `GET` | `/cash_registers` | Listar caixas |
| `GET` | `/cash_registers/:id` | Visualizar caixa |
| `POST` | `/cash_registers/open` | Abrir caixa |
| `POST` | `/cash_registers/close` | Fechar caixa |
| `POST` | `/cash_registers/manual_entry` | Lançamento manual |

### Usuários

| Método | Endpoint | Descrição |
|--------|----------|-----------|
| `GET` | `/users` | Listar usuários da loja |
| `POST` | `/users` | Criar usuário |
| `GET` | `/users/:id` | Visualizar usuário |
| `PUT` | `/users/:id` | Atualizar usuário |
| `DELETE` | `/users/:id` | Remover usuário |

---

## WebSocket (Real-time)

A aplicação usa **AnyCable** para comunicação em tempo real via WebSocket.

### Channels Disponíveis

```mermaid
flowchart LR
    subgraph Channels
        OC["OrderChannel\norder_{id}"]
        OAC["OrderAdminChannel\norder_admin_{shop_id}"]
        COC["CustomerOrdersChannel\ncustomer_orders_{customer_id}"]
    end

    subgraph Events
        E1["order_updated"]
        E2["orders_updated"]
    end

    subgraph Subscribers
        Customer["📱 Cliente"]
        Admin["💻 Admin Loja"]
        Kitchen["🍳 Cozinha"]
    end

    OC --> E1 --> Customer
    OAC --> E1 --> Admin
    OAC --> E1 --> Kitchen
    COC --> E2 --> Customer
```

### Conexão WebSocket

```javascript
// Exemplo de conexão (JavaScript)
const cable = ActionCable.createConsumer('ws://localhost:8080/cable');

// Inscrever-se nas atualizações de um pedido
cable.subscriptions.create(
  { channel: 'OrderChannel', order_id: 123 },
  {
    received(data) {
      console.log('Pedido atualizado:', data);
    }
  }
);

// Inscrever-se em todos os pedidos da loja (admin)
cable.subscriptions.create(
  { channel: 'OrderAdminChannel', shop_id: 1 },
  {
    received(data) {
      console.log('Pedidos da loja atualizados:', data);
    }
  }
);
```

---

## Estrutura do Projeto

```
versapi/
├── app/
│   ├── channels/           # WebSocket channels
│   │   ├── order_channel.rb
│   │   ├── order_admin_channel.rb
│   │   └── customer_orders_channel.rb
│   │
│   ├── controllers/        # API Controllers
│   │   ├── concerns/
│   │   │   ├── user_authenticatable.rb
│   │   │   └── customer_authenticatable.rb
│   │   ├── customers/      # Namespace cliente
│   │   └── *.rb
│   │
│   ├── models/             # ActiveRecord Models
│   │   ├── shop.rb
│   │   ├── order.rb
│   │   ├── catalog_item.rb
│   │   └── ...
│   │
│   ├── serializers/        # JSON:API Serializers
│   │   ├── order_serializer.rb
│   │   ├── shop_serializer.rb
│   │   └── ...
│   │
│   └── services/           # Business Logic (Interactor)
│       ├── auth/
│       │   └── jwt/
│       │       ├── encode_token.rb
│       │       └── decode_token.rb
│       ├── orders/
│       │   ├── organizers/
│       │   │   └── create.rb
│       │   └── interactors/
│       │       ├── find_shop.rb
│       │       ├── create.rb
│       │       ├── create_address.rb
│       │       ├── create_items.rb
│       │       ├── calculate_items_total.rb
│       │       ├── calculate_delivery_fee.rb
│       │       └── calculate_order_total.rb
│       └── ...
│
├── config/
│   ├── routes.rb           # Rotas da API
│   ├── database.yml        # Configuração PostgreSQL
│   ├── cable.yml           # ActionCable config
│   └── queue.yml           # Solid Queue config
│
├── db/
│   ├── schema.rb           # Schema atual
│   └── migrate/            # Migrations
│
├── spec/                   # Testes RSpec
│   ├── models/
│   ├── controllers/
│   ├── services/
│   └── factories/
│
├── Dockerfile              # Imagem Docker de produção
├── Procfile                # Processos de produção
├── Procfile.dev            # Processos de desenvolvimento
├── .mise.toml              # Versões das ferramentas
└── anycable.toml           # Configuração AnyCable
```

---

## Testes

O projeto usa **RSpec** para testes.

```bash
# Executar todos os testes
bundle exec rspec

# Executar testes específicos
bundle exec rspec spec/models/
bundle exec rspec spec/services/

# Com cobertura de código
COVERAGE=true bundle exec rspec
```

### Estrutura de Testes

```
spec/
├── factories/          # FactoryBot factories
├── models/             # Testes de models
├── controllers/        # Testes de controllers
├── services/           # Testes de services/interactors
└── support/            # Helpers e configurações
```

---

## Deploy

### Docker

```bash
# Build da imagem
docker build -t versapi .

# Executar container
docker run -p 3000:3000 \
  -e DATABASE_URL=postgres://... \
  -e JWT_SECRET_KEY=... \
  versapi
```

### Kamal

O projeto está configurado para deploy com [Kamal](https://kamal-deploy.org/):

```bash
# Deploy para produção
kamal deploy

# Setup inicial
kamal setup
```

### Processos em Produção

```
Procfile:
  web: bundle exec puma -C config/puma.rb
  redis: redis-server
```

---

## Dependências Principais

| Gem | Versão | Propósito |
|-----|--------|-----------|
| `rails` | ~> 8.0.1 | Framework web |
| `pg` | ~> 1.1 | Adaptador PostgreSQL |
| `puma` | >= 5.0 | Servidor web |
| `bcrypt` | ~> 3.1.7 | Hash de senhas |
| `jwt` | * | Autenticação JWT |
| `interactor` | ~> 3.0 | Service objects |
| `jsonapi-serializer` | * | Serialização JSON:API |
| `friendly_id` | ~> 5.5.0 | Slugs amigáveis |
| `paranoia` | * | Soft delete |
| `anycable-rails` | * | WebSocket de alta performance |
| `solid_queue` | * | Fila de jobs no banco |
| `solid_cache` | * | Cache no banco |
| `solid_cable` | * | ActionCable no banco |
| `redis` | * | Cache e PubSub |
| `rack-cors` | * | CORS |

---

## Licença

Este projeto é proprietário. Todos os direitos reservados.

---

## Contato

**Versadelivery**
[versadelivery.com.br](https://versadelivery.com.br)
