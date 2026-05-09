# frozen_string_literal: true

module RigidWorkflow
  # Processes timed signals that have expired.
  # Runs on the :timers queue.
  class TimerJob < ::ActiveJob::Base
    queue_as :timers

    def perform(signal_id)
      Signal.process_signal(signal_id)
    end
  end
end
