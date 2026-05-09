# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Signal do
  describe ".process_signal" do
    let(:run) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :running
      )
    end
    let(:signal) do
      RigidWorkflow::Signal.create!(workflow_run: run, name: "test_signal")
    end

    it "processes the signal and schedules workflow" do
      expect(RigidWorkflow::Orchestrator).to receive(:schedule).with(run)
      result = RigidWorkflow::Signal.process_signal(signal.id)
      expect(result).to be true
    end

    it "returns false if signal is nil" do
      result = RigidWorkflow::Signal.process_signal(nil)
      expect(result).to be false
    end

    it "returns false if workflow run is deleted" do
      run.destroy!
      result = RigidWorkflow::Signal.process_signal(signal.id)
      expect(result).to be false
    end

    it "returns false if workflow is finished" do
      run.update!(status: :completed)
      result = RigidWorkflow::Signal.process_signal(signal.id)
      expect(result).to be false
    end

    it "returns false if signal already received" do
      signal.update!(received_at: 1.hour.ago)
      result = RigidWorkflow::Signal.process_signal(signal.id)
      expect(result).to be false
    end

    it "marks signal as received when signal is not yet expired" do
      signal.update!(expires_at: Time.current + 1.hour)
      expect(RigidWorkflow::Orchestrator).to receive(:schedule).with(run)
      result = RigidWorkflow::Signal.process_signal(signal.id)
      expect(result).to be true
      expect(signal.reload.received_at).to be_present
    end
  end
end
