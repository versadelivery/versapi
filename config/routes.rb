Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  post "login", to: "sessions#login"
  get "auth/me", to: "sessions#me"

  # Password recovery
  post "forgot_password", to: "passwords#forgot"
  post "reset_password", to: "passwords#reset"

  # Super Admin routes
  namespace :super_admins do
    post "login", to: "sessions#login"
    get "dashboard", to: "dashboard#show"
    resources :groups, only: [ :index ]
    resources :shops, only: [ :index, :update ] do
      member do
        patch :block
        patch :unblock
        patch :referrer
        post :approve
        post :disapprove
        post :impersonate
        post :payouts, to: "payouts#create"
        patch :commissions_block, to: "shops#commissions_block"
        patch :commissions_unblock, to: "shops#commissions_unblock"
      end
    end
    resources :billings, only: [ :index ] do
      collection do
        get :summary
        post :generate
      end
    end
    get "billing_tiers", to: "billing_tiers#index"
    put "billing_tiers", to: "billing_tiers#update"
    resources :commissions, only: [ :index ] do
      collection do
        get :summary
      end
      member do
        patch :release
      end
    end
    resources :payouts, only: [ :update ]
  end

  get "billing_tiers", to: "billing_tiers#index"

  post "shops", to: "shops#create"
  get "shops", to: "shops#show"
  put "shops", to: "shops#update"
  get "shops/status", to: "shops#status"

  # Group & branches management (Master / accessible shops)
  get "group", to: "groups#show"
  put "group", to: "groups#update"
  get "group/shops", to: "group_shops#index"
  post "group/shops", to: "group_shops#create"
  patch "group/shops/reorder", to: "group_shops#reorder"
  patch "group/shops/:id/status", to: "group_shops#update_status"

  resources :catalog_groups do
    collection do
      patch :reorder
    end
  end
  resources :catalog_categories do
    collection do
      patch :reorder
    end
  end
  resources :catalog_items, except: [ :index ] do
    member do
      post :duplicate
    end
    collection do
      patch :reorder
      get :code_check
      patch :bulk_update
    end
  end
  resource :catalog_template, only: [ :show ] do
    post :apply
  end
  resources :catalog_complement_groups do
    member do
      post :duplicate
    end
  end
  resources :ingredients do
    member do
      patch :toggle_stock
    end
  end
  resources :coupons
  post "coupons/validate", to: "coupons/validate#create"

  resources :users, except: [ :new, :edit ]
  resources :admin_customers, only: [ :index, :show, :create, :update ] do
    member do
      patch :toggle_block
      get :addresses
      post :addresses, action: :create_address
      patch "addresses/:address_id", action: :update_address
      delete "addresses/:address_id", action: :destroy_address
    end
  end

  resources :orders, only: [ :create, :index, :show, :update ] do
    member do
      patch :edit
      post :print_jobs, to: "print_jobs#create"
      post :confirm_scheduled
      post :release_scheduled
    end
  end
  get "print_jobs/next", to: "print_jobs#next"
  get "print_jobs/unprinted", to: "print_jobs#unprinted"
  patch "print_jobs/:id/retry", to: "print_jobs#requeue"
  patch "print_jobs/:id/complete", to: "print_jobs#complete"
  patch "print_jobs/:id/fail", to: "print_jobs#fail"
  get "orders/:order_id/delivery_route", to: "orders/delivery_routes#show"
  # Horários disponíveis para agendar pedido (site, PDV e app usam o mesmo)
  get "scheduling/slots", to: "scheduling#slots"
  resources :order_reviews, only: [ :index ]
  post "reviews", to: "order_reviews#create"
  get "reviews/:id", to: "order_reviews#show"

  resources :tables do
    collection do
      patch :update_positions
    end
  end
  resources :table_sessions, only: [ :index, :show ] do
    collection do
      post :open
    end
    member do
      post :close
    end
  end

  resources :cash_registers, only: [ :index, :show ]
  post "cash_registers/open", to: "cash_registers#open_cash_register"
  post "cash_registers/close", to: "cash_registers#close_cash_register"
  post "cash_registers/manual_entry", to: "cash_registers#manual_entry"

  namespace :customers do
    get "groups/:group_slug", to: "groups#show"
    get "groups/:group_slug/shops/:shop_slug", to: "groups#shop"
    post "groups/:group_slug/nearest_shops", to: "groups#nearest_shops"
    get "geocoding/autocomplete", to: "/geocoding#autocomplete"

    resources :shops, only: [ :show, :index ] do
      resources :order_reviews, only: [ :index ]
    end

    post "register", to: "sessions#register"
    post "login", to: "sessions#login"

    resources :orders, only: [ :create, :index ] do
      collection do
        get :by_phone
        get :last_order_info
      end
    end
  end

  get "shop_delivery_configs", to: "shop_delivery_configs#show"
  put "shop_delivery_configs", to: "shop_delivery_configs#update"

  get "shop_payment_configs", to: "shop_payment_configs#show"
  put "shop_payment_configs", to: "shop_payment_configs#update"
  post "shop_payment_configs/generate_pix_key_otp", to: "shop_payment_configs#generate_pix_key_otp"
  put "shop_payment_configs/update_pix_key", to: "shop_payment_configs#update_pix_key"

  get "shop_schedule_configs", to: "shop_schedule_configs#show"
  put "shop_schedule_configs", to: "shop_schedule_configs#update"

  resources :shop_working_schedules, only: [ :index, :create, :update, :destroy ]

  get "shop_order_flow_configs", to: "shop_order_flow_configs#show"
  put "shop_order_flow_configs", to: "shop_order_flow_configs#update"

  get "shop_printer_configs", to: "shop_printer_configs#show"
  put "shop_printer_configs", to: "shop_printer_configs#update"

  get "geocoding/autocomplete", to: "geocoding#autocomplete"
  get "geocoding/reverse", to: "geocoding#reverse"
  post "delivery_quotes", to: "delivery_quotes#create"

  post "shop_delivery_neighborhoods", to: "shop_delivery_neighborhoods#create"
  put "shop_delivery_neighborhoods/:id", to: "shop_delivery_neighborhoods#update"
  delete "shop_delivery_neighborhoods/:id", to: "shop_delivery_neighborhoods#destroy"

  # Reports
  namespace :reports do
    get :weekly_summary, to: "weekly_summary#index"
    get :monthly_revenue, to: "monthly_revenue#index"
    get :sales_by_period, to: "sales_by_period#index"
    get :average_ticket, to: "average_ticket#index"
    get :sales_by_item, to: "sales_by_item#index"
    get :top_customers, to: "top_customers#index"
    get :payment_methods, to: "payment_methods#index"
    get :store_credit_receivables, to: "store_credit_receivables#index"
    get :sales_by_hour, to: "sales_by_hour#index"
    get :sales_by_weekday, to: "sales_by_weekday#index"
    get :sales_by_neighborhood, to: "sales_by_neighborhood#index"
    get :customer_acquisition, to: "customer_acquisition#index"
    get :sales_by_channel, to: "sales_by_channel#index"
    get :discounted_orders, to: "discounted_orders#index"
    get :average_prep_time, to: "average_prep_time#index"
    get :average_delivery_time, to: "average_delivery_time#index"
    get :item_profitability, to: "item_profitability#index"
    get :sales_by_user, to: "sales_by_user#index"
    get :sales_by_delivery_person, to: "sales_by_delivery_person#index"
    get :item_modifications, to: "item_modifications#index"
    get :payment_modifications, to: "payment_modifications#index"
    get :cancelled_orders, to: "cancelled_orders#index"
    get :price_modifications, to: "price_modifications#index"
    get :cash_register_statement, to: "cash_register_statement#index"
    get :visitors, to: "visitors#index"
    get :delivery_fees, to: "delivery_fees#index"
    get :coupon_usage, to: "coupon_usage#index"
    get :orders_by_payment_method, to: "orders_by_payment_method#index"
    get :statement, to: "statement#index"
    get :statement_periods, to: "statement_periods#show"
    put :statement_periods, to: "statement_periods#update"
  end

  # Reseller / referral routes (shop-scoped)
  get "referrals", to: "referrals#index"
  get "commissions", to: "commissions#index"
  get "commissions/summary", to: "commissions#summary"
  resources :commission_payouts, only: [ :index ]
  get "shop_reseller_config", to: "shop_reseller_configs#show"
  put "shop_reseller_config", to: "shop_reseller_configs#update"

  # Billing routes
  get "shop_billing_configs", to: "shop_billing_configs#show"
  put "shop_billing_configs", to: "shop_billing_configs#update"

  resources :monthly_charges, only: [ :index, :show ] do
    collection do
      get :current
      get :summary
    end
  end

  # Delivery person routes
  namespace :delivery do
    resources :orders, only: [ :index, :update ]
  end

  # Webhooks (public endpoints)
  namespace :webhooks do
    post "asaas", to: "asaas#receive"
    post "asaas/orders/:shop_id", to: "asaas#receive_order"
  end

  # Sidekiq Web UI (for development/admin)
  require "sidekiq/web"
  Sidekiq::Web.use ActionDispatch::Cookies
  Sidekiq::Web.use ActionDispatch::Session::CookieStore, key: "_versapi_sidekiq_session"
  # Em produção só existe com usuário e senha nas envs; sem elas a rota nem é montada
  if Rails.env.production?
    sidekiq_user, sidekiq_password = ENV.values_at("SIDEKIQ_USERNAME", "SIDEKIQ_PASSWORD")
    if sidekiq_user.present? && sidekiq_password.present?
      protected_sidekiq = Rack::Auth::Basic.new(Sidekiq::Web, "Sidekiq") do |user, password|
        ActiveSupport::SecurityUtils.secure_compare(user, sidekiq_user) &
          ActiveSupport::SecurityUtils.secure_compare(password, sidekiq_password)
      end
      mount protected_sidekiq => "/sidekiq"
    end
  else
    mount Sidekiq::Web => "/sidekiq"
  end

  # Letter Opener Web (development only - view sent emails)
  if Rails.env.development?
    mount LetterOpenerWeb::Engine, at: "/letter_opener"
  end

  # Mount ActionCable
  mount ActionCable.server => "/cable"
end
