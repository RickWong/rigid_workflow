# frozen_string_literal: true

module RigidWorkflow
  # Represents a single execution attempt of a step.
  # Tracks attempt-specific status, input/output, and error details.
  #
  # Step ↔ StepAttempt Relationship:
  #
  # Step (1) ──── (has_many) ────> StepAttempt (N)
  #   - step_name                           - attempt_number
  #   - activity_class                       - status
  #   - input                               - input
  #   - status                              - output
  #   - max_attempts                        - error_details
  #   - scheduled_at                        - started_at
  #                                          - finished_at
  #                                          - failed_at
  #
  # Query current state: step.current_attempt
  # Query history: step.attempts
  class StepAttempt < ::ActiveRecord::Base
    self.table_name = "rigid_workflow_step_attempts"

    belongs_to :step,
               class_name: "RigidWorkflow::Step",
               foreign_key: "rigid_workflow_step_id"

    before_create :generate_uuid

    enum :status,
         {
           pending: "pending",
           running: "running",
           completed: "completed",
           failed: "failed"
         },
         default: :running

    validates :rigid_workflow_step_id, presence: true
    validates :attempt_number, presence: true, numericality: { greater_than: 0 }

    private

    def generate_uuid
      self.id ||= RigidWorkflow::IdGenerator.uuid_v7
    end
  end
end
