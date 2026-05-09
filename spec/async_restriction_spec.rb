# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Async step restriction" do
  let(:run) do
    RigidWorkflow::Run.create!(
      workflow_class: "TestWorkflow",
      params: {
        test: true
      }
    )
  end

  it "suspends when an async step is defined outside of a parallel or race block" do
    runner = RigidWorkflow::WorkflowRunner.new(run)

    expect {
      runner.run { step(:async_step, TestWorkflows::TestActivity, async: true) }
    }.to throw_symbol(:suspend)
  end

  it "allows an async step inside a parallel block" do
    runner = RigidWorkflow::WorkflowRunner.new(run)

    expect {
      runner.run do
        parallel :parallel_test do
          step(:async_step, TestWorkflows::TestActivity, async: true)
        end
      end
    }.to throw_symbol(:suspend)
  end
end
