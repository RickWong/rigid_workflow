# frozen_string_literal: true

module RigidWorkflow
  # Represents the result of a workflow step execution.
  class StepResult
    # @api private
    def initialize(status, output = {})
      @status = status.to_s
      @output = (output || {}).with_indifferent_access
    end

    # Returns true if the step completed successfully.
    # @return [Boolean]
    def success?
      @status == "completed"
    end

    # Returns true if the step failed all retry attempts.
    # @return [Boolean]
    def failure?
      @status == "failed"
    end

    delegate :[], to: :@output

    # Returns the output as a hash.
    # @return [Hash]
    def to_h
      @output.to_h
    end
  end

  # Exception raised when an activity fails after all retry attempts.
  class ActivityFailedError < StandardError
    def initialize(step)
      @step = step
      super(
        "Activity #{step.activity_class} (step: #{step.step_name}) failed after #{step.attempt_count} attempts"
      )
    end
  end

  # Exception raised when parallel or race blocks are nested.
  class NestedBlockError < StandardError
  end

  # Exception raised when an activity has a duplicate name.
  class DuplicateNameError < StandardError
  end
end
