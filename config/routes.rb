Rails.application.routes.draw do
get "up" => "rails/health#show", as: :rails_health_check
namespace :api do
namespace :v1 do
resource :session, only: %i[create destroy]
resources :wallets, only: %i[index show] do
get :directory, on: :collection
member do
post :deposit
post :withdraw
post :transfer
end
resources :transactions, only: :index
end
resources :stock_prices, only: [] do
collection do
get :price
get :prices
get :price_all
end
end
end
end
end
