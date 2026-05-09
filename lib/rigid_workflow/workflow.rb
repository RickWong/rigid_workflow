require "forwardable"

module RigidWorkflow
  # Base class for all workflow definitions.
  # Subclasses must implement the #run method.
  class Workflow
    extend Forwardable

    class_attribute :workflow_version, default: 1

    # Sets the version for this workflow class.
    # @param value [Integer] The version number
    # @return [Integer]
    def self.version(value)
      self.workflow_version = value
    end

    # Starts a workflow run for this class
    # @param params [Hash] Initial parameters
    # @return [RigidWorkflow::Run] The created workflow run
    def self.start!(params = {})
      RigidWorkflow::Orchestrator.start(self, params)
    end

    # @api private
    def initialize(workflow_run)
      @workflow_run = workflow_run
      @run_version = workflow_run.version
      @runner = WorkflowRunner.new(workflow_run)
      @params = workflow_run.params.with_indifferent_access
    end

    # The main workflow logic. Must be implemented by subclasses.
    def run
      raise NotImplementedError, "Subclass must implement #run"
    end

    # Logs a message that is persisted and associated with the workflow run.
    # @param message [String] The message to log
    def log(message, severity: Logger::INFO)
      return if !RigidWorkflow.config.logging? && Rails.env.test?

      @log_index ||= 0
      @log_index += 1

      memo "log_#{@log_index}" do
        puts message unless Rails.env.test?
        log_to_rails(severity, message)
      end
    end

    def log_to_rails(severity, message)
      Rails.logger.log(severity, "[#{@workflow_run.id.to_s[0..12]}] #{message}")
    end

    # Delegate these methods to the @runner object
    def_delegators :@runner, :step, :memo, :loop, :wait, :parallel, :race
  end
end
