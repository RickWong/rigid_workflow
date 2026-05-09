# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Step do
  describe ".execute_activity" do
    let(:run) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :running
      )
    end
    let(:step) do
      RigidWorkflow::Step.create!(
        workflow_run: run,
        step_name: "test_step",
        activity_class: "TestWorkflows::TestActivity",
        status: :pending
      )
    end

    it "executes the activity and completes the step" do
      RigidWorkflow::Step.execute_activity(step.id)

      step.reload
      expect(step).to be_completed
      expect(step.output).to eq({ "message" => "Hello", "performed" => true })
    end

    it "schedules the workflow after completion" do
      expect(RigidWorkflow::Orchestrator).to receive(:schedule).with(run)
      RigidWorkflow::Step.execute_activity(step.id)
    end

    it "fails the step on error" do
      step.update!(activity_class: "TestWorkflows::FailingActivity")
      expect { RigidWorkflow::Step.execute_activity(step.id) }.to raise_error(
        StandardError
      )
      step.reload
      expect(step).to be_failed
      expect(step.error_details["error"]).to be_present
    end

    it "returns false if workflow run is deleted" do
      run.destroy!
      result = RigidWorkflow::Step.execute_activity(step.id)
      expect(result).to be false
    end

    it "returns false if workflow is finished" do
      run.update!(status: :completed)
      result = RigidWorkflow::Step.execute_activity(step.id)
      expect(result).to be false
    end

    it "raises for invalid activity class" do
      step.update!(activity_class: "String")
      expect { RigidWorkflow::Step.execute_activity(step.id) }.to raise_error(
        ArgumentError
      )
    end
  end
end
