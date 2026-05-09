# frozen_string_literal: true

require "spec_helper"
require_relative "../../app/jobs/rigid_workflow/timer_job"

RSpec.describe RigidWorkflow::TimerJob do
  describe "#perform" do
    it "processes the signal" do
      run = RigidWorkflow::Run.create!(workflow_class: "TestWorkflow")
      signal =
        RigidWorkflow::Signal.create!(
          rigid_workflow_run_id: run.id,
          name: "test_signal"
        )
      RigidWorkflow::TimerJob.new.perform(signal.id)
    end

    it "handles nil signal_id gracefully" do
      expect { RigidWorkflow::TimerJob.new.perform(nil) }.not_to raise_error
    end
  end
end
