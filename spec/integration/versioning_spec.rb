# frozen_string_literal: true

require "spec_helper"

class SyncActivityA < RigidWorkflow::Activity
  def perform(**)
    @workflow_run_id
  end
end

class WorkflowV1 < RigidWorkflow::Workflow
  version 1

  def run
    step :a, SyncActivityA
    wait :sig1
  end
end

class WorkflowV2 < RigidWorkflow::Workflow
  version 2

  def run
    step :a, SyncActivityA
    memo :versions do
      "#{@run_version} and #{self.workflow_version}"
    end
  end
end

class VersionCheckActivity < RigidWorkflow::Activity
  def perform(**)
    run = RigidWorkflow::Run.find(@workflow_run_id)
    {
      version_from_run: run.version,
      version_from_class: run.workflow_class.constantize.workflow_version
    }
  end
end

class WorkflowV3 < RigidWorkflow::Workflow
  version 3

  def run
    step :a, SyncActivityA
    step :check, VersionCheckActivity
  end
end

RSpec.describe "Workflow Versioning", type: :integration do
  it "can resume a waiting workflow" do
    run = RigidWorkflow::Run.create!(workflow_class: "WorkflowV1", version: 1)
    run.start!

    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    expect(run).not_to be_completed
    expect(run.steps.find_by(step_name: "a", status: "completed")).not_to be_nil
    expect(run.signals.find_by(name: "sig1", received_at: nil)).not_to be_nil

    run.emit_signal("sig1", payload: "ok")
    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    expect(run).to be_completed
    expect(run.signals.find_by(name: "sig1")).not_to be_nil
  end

  it "defaults to version 1 when not specified" do
    expect(RigidWorkflow::Workflow.workflow_version).to eq(1)
  end

  it "allows setting custom version via class method" do
    expect(WorkflowV1.workflow_version).to eq(1)
    expect(WorkflowV2.workflow_version).to eq(2)
    expect(WorkflowV3.workflow_version).to eq(3)
  end

  it "different versions available in workflow" do
    run = RigidWorkflow::Orchestrator.start(WorkflowV1)
    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    expect(run).not_to be_completed
    expect(run.iterations).to eq 1
    expect(run.version).to eq 1

    run.update!(workflow_class: "WorkflowV2")
    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    expect(run).to be_completed
    expect(run.iterations).to eq 2
    expect(run.version).to eq 1
    expect(run.memory["memo_versions"]).to eq "1 and 2"
  end

  it "different versions available in activity" do
    run = RigidWorkflow::Orchestrator.start(WorkflowV1)
    RigidWorkflow::Orchestrator.advance!(run)

    expect(run).not_to be_completed
    expect(run.iterations).to eq(1)
    expect(run.version).to eq(1)

    run.update!(workflow_class: "WorkflowV3")
    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    expect(run).to be_completed
    expect(run.iterations).to eq(2)
    expect(run.version).to eq(1)
    step = run.steps.last
    expect(step.output["version_from_run"]).to eq(1)
    expect(step.output["version_from_class"]).to eq(3)
  end
end
