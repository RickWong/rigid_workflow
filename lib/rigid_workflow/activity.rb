# frozen_string_literal: true

module RigidWorkflow
  # Base class for all activities.
  # Activities represent a single, idempotent unit of work within a workflow.
  class Activity
    class_attribute :configs, default: { force_async: false }

    # Forces all instances of this activity to run asynchronously.
    # @param value [Boolean]
    def self.force_async(value)
      self.configs = self.configs.merge(force_async: value)
      self
    end

    # @return [Boolean] Whether this activity is forced to run asynchronously
    def self.force_async?
      self.configs[:force_async] == true
    end

    # @api private
    def initialize(step)
      @workflow_run_id = step.rigid_workflow_run_id
      @step_name = step.step_name
      @step = step
    end

    # The main activity logic. Must be implemented by subclasses.
    # @param args [Hash] Keyword arguments passed from the workflow step input
    # @return [Object] The result of the activity, which will be persisted
    def perform(**args)
      return if Rails.env.test? && !RigidWorkflow.config.logging?
      raise NotImplementedError, "Subclass must implement #perform"
    end

    # Logs a message associated with this activity execution.
    # @param message [String]
    def log(message, severity: Logger::INFO)
      return if !RigidWorkflow.config.logging? && Rails.env.test?

      puts message unless Rails.env.test?
      Rails.logger.log(
        severity,
        "[#{@workflow_run_id.to_s[0..12]}][#{@step_name}] #{message}"
      )
    end

    # Called during compensation to undo this activity's side effects.
    # @step is available with full access to output/input via current_attempt.
    # Override in subclasses. Default does nothing.
    def compensate
    end
  end
end
