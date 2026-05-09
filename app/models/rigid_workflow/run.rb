# frozen_string_literal: true

require "active_record"
require "action_view"

module RigidWorkflow
  # Represents an execution of a workflow.
  class Run < ::ActiveRecord::Base
    self.table_name = "rigid_workflow_runs"

    has_many :steps,
             class_name: "RigidWorkflow::Step",
             foreign_key: "rigid_workflow_run_id",
             dependent: :destroy
    has_many :signals,
             class_name: "RigidWorkflow::Signal",
             foreign_key: "rigid_workflow_run_id",
             dependent: :destroy

    def memory
      super || {}
    end

    def memory=(value)
      raise "Immutable once finished" if finished?
      super(value)
    end

    def read_only?
      completed?
    end

    before_create :generate_uuid

    enum :status,
         {
           pending: "pending",
           running: "running",
           completed: "completed",
           failed: "failed",
           compensating: "compensating"
         },
         default: :pending

    OPEN_STATES = %w[pending running compensating].freeze

    def finished?
      completed? || failed?
    end

    def duration
      return nil if started_at.nil? || finished_at.nil?

      finished_at - started_at
    end

    validates :workflow_class, presence: true
    validates :version,
              presence: true,
              numericality: {
                only_integer: true,
                greater_than: 0
              }

    def start!
      self.status = :running
      self.started_at = Time.current
      save!(context: :state_change)
    end

    def finish!
      RigidWorkflow.instrument("workflow.complete", run_id: id) do
        self.status = :completed
        self.finished_at = Time.current
        save!(context: :state_change)
        cleanup_signals!
      end
    end

    def fail!
      RigidWorkflow.instrument("workflow.fail", run_id: id) do
        self.status = :failed
        save!(context: :state_change)
        cleanup_signals!
      end
    end

    def compensate!
      # Set status to compensating BEFORE transaction so it persists on failure
      update!(status: :compensating) unless compensating?

      transaction do
        # Find completed steps in reverse order (last completed = first to compensate)
        steps
          .where(status: :completed)
          .order(id: :desc)
          .find_each do |step|
            activity_class = step.activity_class.constantize
            activity = activity_class.new(step)
            activity.compensate
            step.update!(status: :compensated)
          end
      end

      # If we get here, compensation succeeded
      update!(status: :failed)
    rescue => error
      # If compensation fails mid-way, run stays :compensating (NOT failed)
      raise error
    end

    def retry!
      raise "Workflow cannot be retried when #{status}" unless failed? || running?

      transaction do
        self.status = :running
        save!(context: :state_change)

        failed_steps = steps.where(status: :failed)
        failed_steps.each do |step|
          step.update!(status: :pending)
        end
        failed_step_ids = failed_steps.pluck(:id)
        failed_step_ids.each do |step_id|
          RigidWorkflow.instrument("step.retry", run_id: id, step_id: step_id)
        end

        Orchestrator.schedule(self)
      end
    end

    def cancel!
      raise "Workflow is already finished" if finished?

      transaction do
        self.status = :failed
        save!(context: :state_change)
        # ActiveJob::Base.limits_concurrency ensures only one ActivityJob
        # runs per step_id at a time, so race condition on attempt
        # creation is not possible for a single step.
        open_steps = steps.where(status: OPEN_STATES).includes(:attempts)
        open_step_ids = open_steps.pluck(:id)
        open_steps.each do |step|
          step.attempts.last&.update!(
            status: :failed,
            error_details: {
              "message" => "canceled"
            }
          )
          step.update!(status: :failed)
        end
        open_step_ids.each do |step_id|
          RigidWorkflow.instrument(
            "step.canceled",
            run_id: id,
            step_id: step_id,
            reason: "canceled"
          )
        end
        cleanup_signals!
      end
    end

    def self.bulk_apply(ids, action)
      runs = where(id: ids)
      results = { success: [], failed: [] }

      runs.each do |run|
        begin
          run.send("#{action}!")
          results[:success] << run.id
        rescue StandardError => error
          results[:failed] << { id: run.id, error: error.message }
        end
      end

      results
    end

    def cleanup_signals!
      now = Time.current
      signals
        .where(received_at: nil, canceled_at: nil)
        .where("expires_at IS NULL OR expires_at > ?", now)
        .update_all(canceled_at: now)
    end

    def emit_signal(name, payload = {})
      signal = signals.where(name: name).first!
      RigidWorkflow::Signal.process!(signal, payload)
    end

    def self.filter_runs(statuses = nil, workflow_class: nil)
      relation = self.where(created_at: 1.month.ago..)
      relation = relation.where(status: statuses) if statuses.present?
      relation =
        relation.where(
          workflow_class: workflow_class
        ) if workflow_class.present?
      relation.order(created_at: :desc)
    end

    private

    def generate_uuid
      self.id ||= RigidWorkflow::IdGenerator.uuid_v7
    end
  end
end
