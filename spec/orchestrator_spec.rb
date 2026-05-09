# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Orchestrator do
  describe ".start" do
    it "creates a workflow run and schedules it" do
      expect do
        run = RigidWorkflow::Orchestrator.start(TestWorkflow, { foo: "bar" })
        expect(run).to be_persisted
        expect(run.workflow_class).to eq "TestWorkflow"
        expect(run.params).to eq({ "foo" => "bar" })
      end.to change { RigidWorkflow::Run.count }.by(1)
    end
  end

  describe ".advance!" do
    it "starts a pending workflow" do
      run =
        RigidWorkflow::Run.create!(
          workflow_class: "TestWorkflow",
          status: :pending
        )
      run.start!

      expect do RigidWorkflow::Orchestrator.advance!(run) end.to change {
        run.reload.status
      }.from("running").to("completed")
    end

    it "raises if the workflow class is invalid" do
      class NotAWorkflow
      end

      run =
        RigidWorkflow::Run.create!(
          workflow_class: "NotAWorkflow",
          status: :pending
        )
      run.start!

      expect do RigidWorkflow::Orchestrator.advance!(run) end.to raise_error(
        /not a valid/
      )
    end

    it "fails when workflow is compensating" do
      class CompensateWorkflow < RigidWorkflow::Workflow
        def run
          log "Compensating"
        end
      end

      run =
        RigidWorkflow::Run.create!(
          workflow_class: "CompensateWorkflow",
          status: :compensating
        )

      expect(run).to be_compensating
      expect { RigidWorkflow::Orchestrator.advance!(run) }.to raise_error(
        RuntimeError
      )
      expect(run.reload).to be_compensating
    end

    it "fails the run and re-raises ActivityFailedError when no failed step exists" do
      class OrphanFailWorkflow < RigidWorkflow::Workflow
        def run
          step = @workflow_run.steps.create!(
            step_name: "orphan",
            activity_class: "Test",
            status: :enqueued
          )
          raise RigidWorkflow::ActivityFailedError.new(step)
        end
      end

      run =
        RigidWorkflow::Run.create!(
          workflow_class: "OrphanFailWorkflow",
          status: :pending
        )
      run.start!

      expect(run).to be_running
      expect { RigidWorkflow::Orchestrator.advance!(run) }
        .to raise_error(RigidWorkflow::ActivityFailedError)
      expect(run.reload).to be_failed
    end
  end
end
