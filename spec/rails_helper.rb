# frozen_string_literal: true

require "rails"
require "active_record"
require "action_view"
require "action_controller"
require "active_job"

module TestHelper
  class TestApp < Rails::Application
    config.eager_load = false
    config.assets = Struct.new(:paths, :precompile).new([], [])
    config.importmap = Struct.new(:paths).new([])
    config.secret_key_base = "test_secret_key_base"

    # Add this line to resolve the deprecation warning
    config.active_support.cache_format_version = 7.1

    def self.initialized?
      @initialized ||= false
    end

    def self.initialize!
      require "kaminari" # Load kaminari before initializing the app
      super unless initialized?
      @initialized = true
    end
  end
end

ActiveJob::Base.queue_adapter = :test
ActiveJob::Base.logger = Logger.new(nil) # Silence ActiveJob logs

class ActiveJob::Base
  def self.limits_concurrency(*)
    true
  end
end

ActiveRecord::Base.establish_connection(
  adapter: "sqlite3",
  database: ":memory:"
)

ActiveRecord::Schema.define do
  create_table :rigid_workflow_runs, id: :string, force: true do |t|
    t.string :workflow_class, null: false
    t.integer :version, default: 1, null: false
    t.json :params, default: {}
    t.json :memory, default: {}
    t.string :status, default: "pending", null: false
    t.integer :iterations, default: 0
    t.datetime :started_at
    t.datetime :finished_at
    t.timestamps
  end

  create_table :rigid_workflow_steps, id: :string, force: true do |t|
    t.string :rigid_workflow_run_id, null: false
    t.string :step_name, null: false
    t.string :activity_class, null: false
    t.json :input, default: {}
    t.string :status, default: "pending", null: false
    t.integer :max_attempts, default: 3
    t.datetime :scheduled_at
    t.timestamps
  end

  create_table :rigid_workflow_step_attempts, id: :string, force: true do |t|
    t.string :rigid_workflow_step_id, null: false
    t.integer :attempt_number, null: false
    t.string :status, default: "running", null: false
    t.json :input, default: {}
    t.json :output, default: {}
    t.json :error_details
    t.datetime :started_at
    t.datetime :finished_at
    t.datetime :failed_at
    t.timestamps
  end

  # Indexes for step_attempts
  add_index :rigid_workflow_step_attempts,
            :rigid_workflow_step_id,
            name: "index_rigid_workflow_step_attempts_on_step_id"
  add_index :rigid_workflow_step_attempts,
            %i[rigid_workflow_step_id attempt_number],
            unique: true,
            name: "index_rigid_workflow_step_attempts_on_step_and_attempt"
  add_index :rigid_workflow_step_attempts,
            :status,
            name: "index_rigid_workflow_step_attempts_on_status"

  create_table :rigid_workflow_signals, id: :string, force: true do |t|
    t.string :rigid_workflow_run_id, null: false
    t.string :name, null: false
    t.json :payload, default: {}
    t.datetime :received_at
    t.datetime :canceled_at
    t.datetime :expires_at
    t.timestamps
  end
end
