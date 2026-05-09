# frozen_string_literal: true

require "simplecov"
SimpleCov.start "rails" do
  add_filter "/spec/"
  add_filter "/test_helper.rb"
  add_filter "/lib/generators/"
  add_filter "/app/controllers/rigid_workflow/"
  add_filter "/lib/rigid_workflow/engine.rb"
  add_filter "/lib/rigid_workflow/version.rb"
end

ENV["RAILS_ENV"] = "test"

require_relative "rails_helper"
require "rigid_workflow"
require "database_cleaner"

#
# There's no Zeitwerk so require all the files manually.
require_relative "../app/models/rigid_workflow/run"
require_relative "../app/models/rigid_workflow/step"
require_relative "../app/models/rigid_workflow/step_attempt"
require_relative "../app/models/rigid_workflow/signal"
require_relative "../app/helpers/rigid_workflow/runs_helper"
require_relative "../lib/rigid_workflow/orchestrator"
require_relative "../lib/rigid_workflow/workflow"
require_relative "../lib/rigid_workflow/workflow_runner"
require_relative "../lib/rigid_workflow/activity"
require_relative "../lib/rigid_workflow/id_generator"
require_relative "../lib/rigid_workflow/step_result"

Dir[File.expand_path("fixtures/**/*.rb", __dir__)].each { |f| require f }

RSpec.configure do |config|
  config.include ActiveJob::TestHelper

  config.around(:each) do |example|
    if example.metadata[:no_perform_enqueued]
      example.run
    else
      queue_adapter = ActiveJob::Base.queue_adapter
      old_perform_enqueued_jobs = queue_adapter.perform_enqueued_jobs
      queue_adapter.perform_enqueued_jobs = true

      begin
        example.run
      ensure
        queue_adapter.perform_enqueued_jobs =
          old_perform_enqueued_jobs if queue_adapter.respond_to?(
          :perform_enqueued_jobs=
        )
      end
    end
  end

  config.before(:suite) do
    TestHelper::TestApp.initialize! unless TestHelper::TestApp.initialized?
    RigidWorkflow::Engine.routes.clear!
    DatabaseCleaner.strategy = :transaction
  end

  config.before(:each) { DatabaseCleaner.start }

  config.after(:each) { DatabaseCleaner.clean }

  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end
end
