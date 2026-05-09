# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Step do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }
  let(:step) do
    run.steps.create!(
      step_name: "test_step",
      activity_class: "TestWorkflows::TestActivity"
    )
  end

  describe "status transitions" do
    it "starts as pending" do
      expect(step).to be_pending
    end

    it "can start and creates attempt" do
      step.start!
      expect(step).to be_running
      expect(step.attempts.count).to eq(1)
      expect(step.current_attempt).to be_running
    end

    it "can complete with output and updates attempt" do
      step.start!
      step.complete!(result: "success")
      expect(step).to be_completed
      expect(step.output).to eq({ "result" => "success" })
      expect(step.current_attempt).to be_completed
      expect(step.current_attempt.output).to eq({ "result" => "success" })
    end

    it "can fail and updates attempt" do
      step.start!
      step.fail!(error: "something went wrong")
      expect(step).to be_failed
      expect(step.current_attempt).to be_failed
      expect(step.current_attempt.error_details["error"]).to eq(
        "something went wrong"
      )
    end

    it "tracks multiple attempts" do
      step.start!
      step.complete!(result: "success")
      expect(step.attempts.count).to eq(1)

      # Simulate a retry creating a new attempt
      step.attempts.create!(
        attempt_number: 2,
        status: :running,
        input: step.input
      )
      step.update!(status: :running)
      expect(step.attempts.count).to eq(2)
      expect(step.current_attempt.attempt_number).to eq(2)
    end
  end

  describe "#attempt_count" do
    it "returns number of attempts" do
      expect(step.attempt_count).to eq(0)
      step.start!
      expect(step.attempt_count).to eq(1)
    end
  end

  describe "#current_attempt" do
    it "returns nil when no attempts" do
      expect(step.current_attempt).to be_nil
    end

    it "returns the last attempt" do
      step.start!
      step.attempts.create!(
        attempt_number: 2,
        status: :running,
        input: step.input
      )
      expect(step.reload.current_attempt.attempt_number).to eq(2)
    end
  end

  describe "delegate methods when no attempts exist" do
    it "returns nil for started_at" do
      expect(step.started_at).to be_nil
    end

    it "returns nil for finished_at" do
      expect(step.finished_at).to be_nil
    end

    it "returns nil for failed_at" do
      expect(step.failed_at).to be_nil
    end
  end
end
