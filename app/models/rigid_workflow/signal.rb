# frozen_string_literal: true

module RigidWorkflow
  # Represents a signal for inter-step communication.
  # Supports waiting with optional timeout and payload exchange.
  class Signal < ::ActiveRecord::Base
    self.table_name = "rigid_workflow_signals"

    belongs_to :workflow_run,
               class_name: "RigidWorkflow::Run",
               foreign_key: "rigid_workflow_run_id"

    before_create :generate_uuid

    scope :pending,
          lambda {
            where(received_at: nil, canceled_at: nil).where(
              "expires_at IS NULL OR expires_at > ?",
              Time.current
            )
          }
    scope :received, -> { where.not(received_at: nil) }
    scope :expired,
          -> do
            where(received_at: nil, canceled_at: nil).where(
              "expires_at <= ?",
              Time.current
            )
          end
    scope :canceled, -> { where.not(canceled_at: nil) }

    def received?
      received_at.present?
    end

    def expired?
      expires_at.present? && expires_at <= Time.current
    end

    def self.process!(signal, payload)
      return if signal.received?

      signal.update!(received_at: Time.current, payload: payload)
      RigidWorkflow.instrument(
        "signal.received",
        run_id: signal.rigid_workflow_run_id,
        signal_id: signal.id,
        signal_name: signal.name
      )
      Orchestrator.schedule(signal.workflow_run)
    end

    # Class methods for processing signals.

    class << self # Processes a signal and resumes the workflow if applicable.
      # @param signal_id [Integer] The signal ID to process
      # @return [Boolean] True if signal was processed successfully
      def process_signal(signal_id)
        signal = RigidWorkflow::Signal.find_by(id: signal_id)
        return false if signal.nil? || signal.received?

        run = signal.workflow_run
        return false if !run.present? || run.finished?

        signal.update!(received_at: Time.current)
        RigidWorkflow::Orchestrator.schedule(run)
        true
      end
    end

    private

    def generate_uuid
      self.id ||= RigidWorkflow::IdGenerator.uuid_v7
    end
  end
end
