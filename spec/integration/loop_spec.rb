# frozen_string_literal: true

require "spec_helper"

class LoopActivity < RigidWorkflow::Activity
end

class SingleLoopWorkflow < RigidWorkflow::Workflow
  def run
    loop :items, %i[a b] do |item|
      step :work, LoopActivity
    end
  end
end

class NestedLoopWorkflow < RigidWorkflow::Workflow
  def run
    loop :outer, [1, 2] do |_, o|
      loop :inner, %w[a b] do |_, i|
        step :work, LoopActivity
      end
    end
  end
end

RSpec.describe "SingleLoopWorkflow", type: :integration do
  it "works simply" do
    run = SingleLoopWorkflow.start!

    expect(run.steps.count).to eq(2)
    expect(run.steps.pluck(:step_name).sort).to eq(
      %w[items_0_work items_1_work]
    )
  end
end

RSpec.describe "NestedLoopWorkflow", type: :integration do
  it "works nested" do
    run = NestedLoopWorkflow.start!

    expect(run.steps.count).to eq(4)
    expect(run.steps.pluck(:step_name).sort).to eq(
      %w[
        outer_0_inner_0_work
        outer_0_inner_1_work
        outer_1_inner_0_work
        outer_1_inner_1_work
      ]
    )
  end
end

class AsyncLoopWorkflow < RigidWorkflow::Workflow
  @@global_counter = 0
  @@run_counter = 0

  def run
    @@runcounter = 0

    loop :range, 1..10 do |item, index|
      wait :timer, timeout: 0.seconds

      @@run_counter += 1
      @@global_counter += 1
    end
  end
end

RSpec.describe "AsyncLoopWorkflow", type: :integration do
  it "is resumed", :no_perform_enqueued do
    run = AsyncLoopWorkflow.start!
    RigidWorkflow::Orchestrator.advance!(run)

    expect(AsyncLoopWorkflow.class_variable_get :@@run_counter).to eq 0
    expect(AsyncLoopWorkflow.class_variable_get :@@global_counter).to eq 0

    6.times { RigidWorkflow::Orchestrator.advance!(run) }

    expect(AsyncLoopWorkflow.class_variable_get :@@run_counter).to eq 6
    expect(AsyncLoopWorkflow.class_variable_get :@@global_counter).to eq 6

    7.times { RigidWorkflow::Orchestrator.advance!(run) }

    expect(AsyncLoopWorkflow.class_variable_get :@@run_counter).to eq 10
    expect(AsyncLoopWorkflow.class_variable_get :@@global_counter).to eq 10
  end
end
