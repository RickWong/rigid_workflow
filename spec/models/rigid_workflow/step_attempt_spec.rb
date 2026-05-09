# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::StepAttempt do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }
  let(:step) do
    run.steps.create!(
      step_name: "test_step",
      activity_class: "TestWorkflows::TestActivity"
    )
  end

  describe "associations" do
    it "belongs to step" do
      attempt = step.attempts.create!(attempt_number: 1, status: :running)
      expect(attempt.step).to eq(step)
    end
  end

  describe "validations" do
    it "requires step_id" do
      attempt = described_class.new(attempt_number: 1)
      expect(attempt).to be_invalid
    end

    it "requires attempt_number" do
      attempt = step.attempts.build(status: :running)
      expect(attempt).to be_invalid
    end

    it "requires attempt_number to be positive" do
      attempt = step.attempts.build(attempt_number: 0, status: :running)
      expect(attempt).to be_invalid
    end
  end

  describe "status transitions" do
    it "starts as running by default" do
      attempt = step.attempts.create!(attempt_number: 1, status: :running)
      expect(attempt).to be_running
    end

    it "can complete" do
      attempt = step.attempts.create!(attempt_number: 1, status: :running)
      attempt.update!(
        status: :completed,
        finished_at: Time.current,
        output: {
          result: "done"
        }
      )
      expect(attempt).to be_completed
    end

    it "can fail" do
      attempt = step.attempts.create!(attempt_number: 1, status: :running)
      attempt.update!(status: :failed, failed_at: Time.current)
      expect(attempt).to be_failed
    end
  end

  describe "attempt numbering" do
    it "can track multiple attempts for a step" do
      step.attempts.create!(
        attempt_number: 1,
        status: :failed,
        failed_at: Time.current
      )
      step.attempts.create!(
        attempt_number: 2,
        status: :failed,
        failed_at: Time.current
      )
      step.attempts.create!(
        attempt_number: 3,
        status: :completed,
        finished_at: Time.current
      )

      expect(step.attempts.count).to eq(3)
      expect(step.attempts.pluck(:attempt_number)).to eq([1, 2, 3])
    end
  end
end
