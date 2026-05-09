# frozen_string_literal: true
module RigidWorkflow
  # Serializes workflow runs to JSON for API responses.
  module RunsHelper
    def run_to_json(run)
      {
        workflow: {
          id: run.id,
          workflow_class: run.workflow_class,
          status: run.status,
          version: run.version,
          params: run.params,
          memory: run.memory,
          created_at: run.created_at,
          started_at: run.started_at,
          finished_at: run.finished_at
        },
        steps:
          run.steps.order(created_at: :asc).map { |step| serialize_step(step) },
        signals:
          run
            .signals
            .order(created_at: :asc)
            .map { |signal| serialize_signal(signal) }
      }
    end

    private

    def serialize_step(step)
      attempt = step.current_attempt
      {
        id: step.id,
        step_name: step.step_name,
        activity_class: step.activity_class,
        status: step.status,
        attempt: step.attempt_count,
        max_attempts: step.max_attempts,
        input: step.input,
        output: step.output,
        error_details: step.error_details,
        created_at: step.created_at,
        started_at: attempt&.started_at || step.created_at,
        finished_at: attempt&.finished_at,
        scheduled_at: step.scheduled_at,
        failed_at: attempt&.failed_at
      }
    end

    def serialize_signal(signal)
      {
        id: signal.id,
        name: signal.name,
        payload: signal.payload,
        received_at: signal.received_at,
        canceled_at: signal.canceled_at,
        expires_at: signal.expires_at,
        created_at: signal.created_at,
        updated_at: signal.updated_at
      }
    end
  end
end
