Rails.application.routes.draw do
  devise_for :users

  resources :users, only: [:index, :show, :edit, :update] do
    member do
      get :follows
      get :followers
    end
    resource :relationship, only: [:create, :destroy]
  end

  resources :posts do
    resources :exchanges, only: [:create]
    resources :comments, only: [:create, :destroy]
    resource :favorites, only: [:create, :destroy]
  
    collection do
      get :offers
      get :drafts
      get :ranking
      get :recommended
    end
  end

  resources :exchanges, only: [:index, :show, :update] do
    post :conversation, on: :member
    resources :reviews, only: [:create]
  end

  #DM
  resources :rooms, only: [:index, :create, :show]
  resources :messages, only: [:create]

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
  root :to => 'homes#top'
end
