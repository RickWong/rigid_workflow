# frozen_string_literal: true

require "active_job"
require "active_record"
require "action_view"
require "action_controller"
require "rails"

require "rigid_workflow/engine"

# RigidWorkflow provides a durable workflow orchestration engine for Rails.
# It allows you to define complex business processes as code that are
# persistent, observable, and resilient to failures.
module RigidWorkflow
  #
  # Configuration for RigidWorkflow
  #
  Configuration =
    Struct.new(:admin_controller, :max_attempts, :retry_delay, :logging) do
      def logging?
        logging || false
      end
    end

  # Returns the current configuration
  # @return [Configuration]
  def self.config
    @config ||= Configuration.new(nil, 3, 15.seconds)
  end

  # @yield [config] The current configuration
  def self.configure
    yield config
  end

  #
  # Base exception class for RigidWorkflow errors.
  #
  class Error < StandardError
  end

  #
  # Subscribe to RigidWorkflow events
  #
  # @param event_name [String] The name of the event
  # @yield [payload] The event payload
  def self.on(event_name, &block)
    ActiveSupport::Notifications.subscribe(
      "#{event_name}.rigid_workflow"
    ) do |*args|
      block.call(ActiveSupport::Notifications::Event.new(*args).payload)
    end
  end

  # Instrument a RigidWorkflow event
  # @param event_name [String] The name of the event
  # @param payload [Hash] The event payload
  def self.instrument(event_name, payload = {}, &block)
    ActiveSupport::Notifications.instrument(
      "#{event_name}.rigid_workflow",
      payload,
      &block
    )
  end
end
