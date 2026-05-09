# frozen_string_literal: true

require "spec_helper"

class EmitSignalWorkflow < RigidWorkflow::Workflow
  def run
    parallel :hey do
      wait :signal_1
    end
    step :finish, RigidWorkflow::Activity
  end
end

RSpec.describe "Stateful Signals", type: :integration do
  it "workflow can emit its own signal via emit_signal" do
    run = RigidWorkflow::Orchestrator.start(EmitSignalWorkflow)
    run.reload

    expect(run).to be_running
    expect(run.signals.first).not_to be_received

    run.emit_signal("signal_1")
    run.reload

    expect(run).to be_completed
    expect(run.signals.first).to be_received
  end
end
