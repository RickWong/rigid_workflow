# frozen_string_literal: true

module RigidWorkflow
  # Executes workflow advancement by scheduling the next iteration.
  # Runs on the :workflows queue with per-run concurrency limits.
  class WorkflowJob < ::ActiveJob::Base
    queue_as :workflows
    limits_concurrency group: "rigid_workflow", key: ->(run_id, *) { run_id }

    def perform(run_id)
      workflow_run = RigidWorkflow::Run.find_by(id: run_id)
      return if workflow_run.nil? || workflow_run.finished?

      RigidWorkflow::Orchestrator.advance!(workflow_run)
    end
  end
end
