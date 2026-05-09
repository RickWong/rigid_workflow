# frozen_string_literal: true

return if RigidWorkflow::Engine.routes.named_routes.names.include?(:overview)

RigidWorkflow::Engine.routes.draw do
  get "/" => "workflows#index", :as => :overview

  scope :runs do
    get "/" => "runs#index", :as => :runs
    get "/pending" => "runs#pending_runs", :as => :pending_runs
    get "/active" => "runs#active_runs", :as => :active_runs
    get "/completed" => "runs#completed_runs", :as => :completed_runs
    get "/failed" => "runs#failed_runs", :as => :failed_runs
    get "/:id" => "runs#show", :as => :runs_show
    post "/bulk_action" => "runs#bulk_action", :as => :runs_bulk_action
  end
end
