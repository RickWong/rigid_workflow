# frozen_string_literal: true

module RigidWorkflow
  # Executes a workflow activity.
  # Runs on the :activities queue.
  class ActivityJob < ::ActiveJob::Base
    queue_as :activities
    limits_concurrency group: "rigid_workflow_step", key: ->(step_id, *) { step_id }

    def perform(step_id)
      Step.execute_activity(step_id)
    end
  end
end
