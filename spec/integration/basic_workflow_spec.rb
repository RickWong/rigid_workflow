# frozen_string_literal: true

require "spec_helper"

RSpec.describe "workflow integration", type: :integration do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }

  describe "basic workflow" do
    it "executes steps in order" do
      RigidWorkflow::Orchestrator.advance!(run)

      workflow = TestWorkflow.new(run)
      workflow.run

      expect(run.reload).to be_completed
    end
  end

  describe "workflow with wait" do
    it "suspends and resumes" do
      run = RigidWorkflow::Run.create!(workflow_class: "SignalWorkflow")
      run.start!

      expect(run.reload).to be_running

      RigidWorkflow::Orchestrator.advance!(run)

      run.reload
      expect(run).to be_running
      expect(run.signals.find_by(name: "continue")).to be_present

      run.emit_signal("continue")

      RigidWorkflow::Orchestrator.advance!(run)
      expect(run.reload).to be_completed
    end
  end
end
