# frozen_string_literal: true

require "spec_helper"

class SignalStepOneActivity < RigidWorkflow::Activity
end
class SignalStepTwoActivity < RigidWorkflow::Activity
end

class SimpleSignalWorkflow < RigidWorkflow::Workflow
  def run
    step :start, SignalStepOneActivity
    wait :continue
    step :end, SignalStepTwoActivity
  end
end

class RaceWorkflow < RigidWorkflow::Workflow
  def run
    step :start, SignalStepOneActivity

    race :race_block do
      wait :accepted
      wait :timeout, timeout: 1.day
    end

    step :end, SignalStepTwoActivity
  end
end

RSpec.describe "Signal Workflow", type: :integration do
  it "wait suspends and resumes when signal is emitted" do
    workflow_run = SimpleSignalWorkflow.start!

    expect(
      workflow_run.steps.find_by(step_name: "start", status: "completed")
    ).not_to be_nil
    expect(workflow_run.signals.find_by(name: "continue")).not_to be_nil

    workflow_run.emit_signal("continue")

    expect(workflow_run.reload).to be_completed
  end

  it "stores and returns signal payload" do
    workflow_run = SimpleSignalWorkflow.start!
    RigidWorkflow::Orchestrator.advance!(workflow_run)

    payload = { "user_id" => 123, "action" => "approve" }
    workflow_run.emit_signal("continue", payload)

    signal = workflow_run.signals.find_by(name: "continue")
    expect(signal.payload).to eq(payload.with_indifferent_access)

    expect(workflow_run.reload).to be_completed
  end

  it "race blocks until timer is expired and wins" do
    workflow_run = RaceWorkflow.start!

    expect(workflow_run.reload).to be_running
    expect(workflow_run.signals.reload.find_by(name: "accepted")).not_to be_nil
    expect(workflow_run.signals.reload.find_by(name: "timeout")).not_to be_nil

    workflow_run
      .signals
      .find_by(name: "timeout")
      .update!(expires_at: 1.second.ago)
    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run.reload).to be_completed
  end

  it "race blocks until signal is received and wins" do
    workflow_run = RaceWorkflow.start!
    workflow_run.reload

    expect(workflow_run).to be_running
    expect(workflow_run.signals.find_by(name: "accepted")).not_to be_nil
    expect(workflow_run.signals.find_by(name: "timeout")).not_to be_nil

    workflow_run.emit_signal("accepted")
    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run).to be_completed
  end
end

describe RigidWorkflow::Signal do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }

  before { 3.times { |i| run.signals.create!(name: "signal_#{i}") } }

  it "finds pending signals" do
    expect(run.signals.pending.count).to eq(3)
  end

  it "finds expired signals" do
    expect(run.signals.expired.count).to eq(0)

    run.signals.update_all(expires_at: Time.current - 1.minute)

    expect(run.signals.expired.count).to eq(3)
  end
end
