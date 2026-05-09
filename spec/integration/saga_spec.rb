# frozen_string_literal: true

require "spec_helper"

class SagaStepOneActivity < RigidWorkflow::Activity
  def perform
    { result: "done" }
  end

  def compensate
    # Compensate step one
  end
end

class SagaStepTwoActivity < RigidWorkflow::Activity
  def perform
    raise "Step two failed"
  end
end

class SagaWorkflow < RigidWorkflow::Workflow
  def run
    step :step_one, SagaStepOneActivity
    step :step_two, SagaStepTwoActivity
  end
end

RSpec.describe "Saga Workflow", type: :integration do
  it "auto-triggers compensation when step fails after all retries" do
    workflow_run = SagaWorkflow.start!

    # Complete step one
    step_one = workflow_run.steps.find_by(step_name: "step_one")
    step_one.complete!(result: "done")

    # Make step two exhaust retries
    step_two = workflow_run.steps.find_by(step_name: "step_two")
    3.times do
      step_two.start!
      step_two.fail!(error: "SagaStepTwoActivity", message: "Step two failed")
    end

    # Advance workflow - should trigger auto-compensation
    RigidWorkflow::Orchestrator.advance!(workflow_run)

    # Verify run is failed (not compensated, not compensation_failed)
    expect(workflow_run.reload).to be_failed

    # Verify step one was compensated (in reverse order)
    expect(step_one.reload).to be_compensated
  end
end
