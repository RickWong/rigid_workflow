# frozen_string_literal: true

module RigidWorkflow
  # Represents a single step within a workflow execution.
  # Tracks activity class, status, input/output, and retry attempts.
  class Step < ::ActiveRecord::Base
    self.table_name = "rigid_workflow_steps"

    belongs_to :workflow_run,
               class_name: "RigidWorkflow::Run",
               foreign_key: "rigid_workflow_run_id"

    has_many :attempts,
             class_name: "RigidWorkflow::StepAttempt",
             foreign_key: "rigid_workflow_step_id",
             dependent: :destroy

    before_create :generate_uuid

    enum :status,
         {
           pending: "pending",
           enqueued: "enqueued",
           running: "running",
           waiting: "waiting",
           completed: "completed",
           failed: "failed",
           compensating: "compensating",
           compensated: "compensated"
         },
         default: :pending

    validates :step_name, presence: true
    validates :activity_class, presence: true

    def completed?
      status == "completed"
    end

    def attempt_count
      attempts.count
    end

    def current_attempt
      attempts.last
    end

    def output
      current_attempt&.output || {}
    end

    def error_details
      current_attempt&.error_details
    end

    def started_at
      current_attempt&.started_at
    end

    def finished_at
      current_attempt&.finished_at
    end

    def failed_at
      current_attempt&.failed_at
    end

    def start!
      pending_attempt = attempts.where(status: :pending).last
      if pending_attempt
        pending_attempt.update!(
          status: :running,
          started_at: Time.current
        )
      else
        attempts.create!(
          attempt_number: attempts.count + 1,
          status: :running,
          input: input,
          started_at: Time.current
        )
      end
      update!(status: :running)
    end

    def complete!(output = {})
      RigidWorkflow.instrument(
        "step.complete",
        run_id: rigid_workflow_run_id,
        step_id: id
      ) do
        safe_output =
          if output.nil?
            {}
          elsif !output.is_a?(Hash)
            { result: output }
          else
            output
          end
        current_attempt&.update!(
          status: :completed,
          finished_at: Time.current,
          output: safe_output
        )
        update!(status: :completed)
      end
    end

    def fail!(error_details = {})
      RigidWorkflow.instrument(
        "step.fail",
        run_id: rigid_workflow_run_id,
        step_id: id
      ) do
        current_attempt&.update!(
          status: :failed,
          failed_at: Time.current,
          error_details: error_details
        )
        update!(status: :failed)
      end
    end

    # Class methods for executing activities.
    class << self
      # Executes an activity for a given step.
      # @param step_id [Integer] The step ID to execute
      # @return [Object, false] The activity result or false if not runnable
      def execute_activity(step_id)
        step =
          RigidWorkflow::Step.includes(:workflow_run, :attempts).find_by_id(
            step_id
          )
        return false if step.nil? || step.completed?

        workflow_run = step.workflow_run
        return false unless workflow_run
        return false unless runnable?(workflow_run)

        step.start!

        # brakeman:ignore UnsafeReflection
        # This is intentional - activity_class is a validated string from the workflow definition
        activity_class = step.activity_class.constantize
        unless activity_class && activity_class < RigidWorkflow::Activity
          raise ArgumentError, "#{step.activity_class} is not a valid Activity"
        end

        activity = activity_class.new(step)

        input = step.input.deep_symbolize_keys
        result = activity.perform(**input)

        step.complete!(result)

        RigidWorkflow::Orchestrator.schedule(workflow_run)
        result
      rescue StandardError => error
        step.fail!(
          error: error.class.to_s,
          message: error.message,
          backtrace: error.backtrace&.first(5)
        )
        # Schedule workflow advancement to handle retries or mark workflow as failed (Bug 3 fix)
        if workflow_run && !workflow_run.finished?
          RigidWorkflow::Orchestrator.schedule(workflow_run)
        end
        raise error
      end

      def runnable?(workflow_run)
        workflow_run.present? && !workflow_run.finished?
      end
    end

    private

    def generate_uuid
      self.id ||= RigidWorkflow::IdGenerator.uuid_v7
    end
  end
end
