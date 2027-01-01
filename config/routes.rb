Ryohiseisan::Application.routes.draw do
  if Rails.env.test? || ENV['RYOHI_MOBILE_API'] == '1'
    get '/.well-known/apple-app-site-association', to: 'ios#association', format: false
    get '/ios/callback', to: 'ios#callback', format: false
    get '/oauth/authorize', to: 'oauth/authorizations#new', as: :oauth_authorization
    post '/oauth/authorize', to: 'oauth/authorizations#create'
    delete '/oauth/authorize', to: 'oauth/authorizations#destroy'
    post '/oauth/token', to: 'oauth/tokens#create'
    post '/oauth/revoke', to: 'oauth/tokens#revoke'

    namespace :api, defaults: { format: :json } do
      namespace :v1 do
        get 'me', to: 'travel#me'
        get 'companies', to: 'travel#companies'
        get 'companies/:company_id/options', to: 'travel#options'
        post 'schedules', to: 'travel#create_schedule'
        post 'schedules/:schedule_id/trip_expenses', to: 'travel#add_expense'
        get 'schedules', to: 'travel#schedules'
        get 'schedules/:schedule_id', to: 'travel#schedule'
        get 'employees/:employee_id/monthly_report', to: 'travel#monthly_report'
      end
    end
  end
  get "/up", to: ->(_env) { [200, { "Content-Type" => "text/plain" }, ["ok"]] }

  get "monthly_report/export_to_yayoi/:company_id/:from_month/:to_month", to: 'monthly_reports#export_to_yayoi'
  get "monthly_report/:employee_id(/:year/:month)", to: 'monthly_reports#show', as: :monthly_report
  get "monthly_reports", to: 'monthly_reports#index'
  resources :email, only: [:new, :create]
  resources :password, only: [:new, :create]

  resources :users, except: [ :show ] do
    member do
      get 'email'
      patch 'update_email'
      get 'password'
      patch 'update_password'
      get 'prefecture'
      patch 'update_prefecture'
    end
  end
  get 'activation/:activation_token' => 'users#activation', as: :activation

  resources :companies, except: [:show] do
    member do
      post 'change_daily_allowance'
    end

    resources :employees, except: [:show] do
      collection do
        get 'close'
      end
    end
    resources :daily_allowances
    resources :accommodation_charges
    resources :expense_templates
  end
  resources :schedules do
    collection do
      post 'daily_allowances'
      post 'accommodation_charges'
    end
    resources :trip_expenses do
      member do
        post 'add_template'
      end
      collection do
        post 'merge_template'
      end
    end
  end

  post 'change_company' => "companies#change_company", as: :change_company
#  post 'resent_code' => 'companies#resent_code', as: :resent_code

  get 'email/:login_key/:activate_key' => 'email#activate', as: :email_activate

  get 'password/:login_key/:reset_code', to: 'password#edit', as: :reset_password
  get 'password', to: 'password#new'
  post 'password', to: 'password#create'
  put 'password', to: 'password#update'

  get 'signout' => "session#destroy", as: :signout
  post '/' => "session#create", as: :signin

  get 'menu' => 'session#menu', as: :menu

  get 'privacy_policy', controller: 'web'
  get 'agreement', controller: 'web'
  get 'operating_company', controller: 'web'
  get 'legal', controller: 'web'
  get 'download_ryohikitei', to: 'session#download_ryohikitei'

  namespace 'rabbix' do
    resources :users, only: [ :index ] do
      member do
        get :edit_staff_restrict
        put :update_staff_restrict
        get :edit_expires
        put :update_expires
        put :update_user
      end
    end
    post 'users' => "users#index", as: :search

    get '/' => "users#index", as: :rabbix
    resources :daily_allowances
    resources :accommodation_charges
  end

  # The priority is based upon order of creation: first created -> highest priority.
  # See how all your routes lay out with "rake routes".

  # You can have the root of your site routed with "root"
  # root 'welcome#index'
  root 'session#new'

  # Example of regular route:
  #   get 'products/:id' => 'catalog#view'

  # Example of named route that can be invoked with purchase_url(id: product.id)
  #   get 'products/:id/purchase' => 'catalog#purchase', as: :purchase

  # Example resource route (maps HTTP verbs to controller actions automatically):
  #   resources :products

  # Example resource route with options:
  #   resources :products do
  #     member do
  #       get 'short'
  #       post 'toggle'
  #     end
  #
  #     collection do
  #       get 'sold'
  #     end
  #   end

  # Example resource route with sub-resources:
  #   resources :products do
  #     resources :comments, :sales
  #     resource :seller
  #   end

  # Example resource route with more complex sub-resources:
  #   resources :products do
  #     resources :comments
  #     resources :sales do
  #       get 'recent', on: :collection
  #     end
  #   end

  # Example resource route with concerns:
  #   concern :toggleable do
  #     post 'toggle'
  #   end
  #   resources :posts, concerns: :toggleable
  #   resources :photos, concerns: :toggleable

  # Example resource route within a namespace:
  #   namespace :admin do
  #     # Directs /admin/products/* to Admin::ProductsController
  #     # (app/controllers/admin/products_controller.rb)
  #     resources :products
  #   end
end
