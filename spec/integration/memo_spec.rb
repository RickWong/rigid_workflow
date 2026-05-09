# frozen_string_literal: true

require "spec_helper"

class MemoActivity < RigidWorkflow::Activity
  def perform(val:)
    { processed: true, val: val }
  end
end

class MemoWorkflow < RigidWorkflow::Workflow
  def run
    val = memo(:random_seed) { rand(1..1_000_000) }
    step :process, MemoActivity, input: { val: val }
  end
end

RSpec.describe "Memo Workflow", type: :integration do
  it "memo stores non-deterministic values in memory", :no_perform_enqueued do
    workflow_run = MemoWorkflow.start!

    RigidWorkflow::Orchestrator.advance!(workflow_run)

    workflow_run.reload
    memory = workflow_run.memory

    expect(memory.key?("memo_random_seed")).to be true
    first_val = memory["memo_random_seed"]
    expect(first_val).to be_an(Integer)

    step = workflow_run.steps.find_by(step_name: "process")
    expect(step).not_to be_nil
    expect(step.input["val"]).to eq(first_val)
  end
end
