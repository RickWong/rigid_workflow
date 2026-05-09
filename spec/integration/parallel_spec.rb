# frozen_string_literal: true

require "spec_helper"

class ParallelActivityA < ::RigidWorkflow::Activity
end
class ParallelActivityB < ::RigidWorkflow::Activity
end
class FinalActivity < ::RigidWorkflow::Activity
end

class ParallelWorkflow < RigidWorkflow::Workflow
  def run
    parallel :parallel_block do
      step :a, ParallelActivityA
      step :b, ParallelActivityB
    end
    step :finalize, FinalActivity
  end
end

RSpec.describe "Parallel Workflow", type: :integration do
  it "parallel step enqueues multiple activities", :no_perform_enqueued do
    run = ParallelWorkflow.start!
    RigidWorkflow::Orchestrator.advance!(run)

    expect(run.steps.where(status: :enqueued).count).to eq(2)
    expect(run.steps.pluck(:step_name).sort).to eq(%w[a b])
    expect(run.iterations).to eq(1)

    perform_enqueued_jobs
    expect(run.steps.where(status: :completed).count).to eq(2)
    expect(run.reload).to be_running
    expect(run.iterations).to eq(2)

    perform_enqueued_jobs
    expect(run.steps.where(status: :completed).count).to eq(3)
    expect(run.reload).to be_completed
    expect(run.finished_at).to be_present
    expect(run.iterations).to eq(3)
  end

  it "workflow does not advance until all parallel steps are complete" do
    workflow_run =
      RigidWorkflow::Run.create!(
        workflow_class: "ParallelWorkflow",
        status: "running"
      )
    workflow_run.steps.create!(
      step_name: "a",
      activity_class: "ParallelActivityA",
      status: "completed"
    )
    workflow_run.steps.create!(
      step_name: "b",
      activity_class: "ParallelActivityB",
      status: "running"
    )

    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run.reload).to be_running
    expect(workflow_run.steps.exists?(step_name: "b", status: "running")).to be(
      true
    )
    expect(workflow_run.steps.exists?(step_name: "finalize")).to be(false)
  end

  it "workflow advances once all parallel steps are complete" do
    workflow_run =
      RigidWorkflow::Run.create!(
        workflow_class: "ParallelWorkflow",
        status: "running"
      )
    workflow_run.steps.create!(
      step_name: "a",
      activity_class: "ParallelActivityA",
      status: "completed"
    )
    workflow_run.steps.create!(
      step_name: "b",
      activity_class: "ParallelActivityB",
      status: "completed"
    )

    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(
      workflow_run.steps.exists?(step_name: "finalize", status: "completed")
    ).to be(true)
  end
end

class ParallelWaitWorkflow < RigidWorkflow::Workflow
  def run
    parallel :parallel_wait do
      step :a, ParallelActivityA
      wait :sig1
    end
  end
end

RSpec.describe "Parallel Wait Workflow", type: :integration do
  it "workflow does not advance until wait complete", :no_perform_enqueued do
    workflow_run =
      RigidWorkflow::Run.create!(
        workflow_class: "ParallelWaitWorkflow",
        status: "running"
      )
    workflow_run.steps.create!(
      step_name: "a",
      activity_class: "ParallelActivityA",
      status: "completed"
    )
    workflow_run.signals.create!(name: "sig1")

    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run.reload).to be_running
  end

  it "workflow does not advance until step complete", :no_perform_enqueued do
    workflow_run =
      RigidWorkflow::Run.create!(
        workflow_class: "ParallelWaitWorkflow",
        status: "running"
      )
    workflow_run.steps.create!(
      step_name: "a",
      activity_class: "ParallelActivityA",
      status: "enqueued"
    )
    workflow_run.signals.create!(name: "sig1", received_at: Time.current)

    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run.reload).to be_running
  end

  it "workflow advances once all parallel steps are complete",
     :no_perform_enqueued do
    workflow_run =
      RigidWorkflow::Run.create!(
        workflow_class: "ParallelWaitWorkflow",
        status: "running"
      )
    workflow_run.steps.create!(
      step_name: "a",
      activity_class: "ParallelActivityA",
      status: "completed"
    )
    workflow_run.signals.create!(name: "sig1", received_at: Time.current)

    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run.reload).to be_completed
  end
end
