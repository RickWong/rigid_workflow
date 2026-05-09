# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Workflow logging" do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }

  describe "RigidWorkflow::Workflow#log" do
    context "with logging enabled" do
      before { RigidWorkflow.config.logging = true }

      after { RigidWorkflow.config.logging = false }

      it "logs messages when logging is enabled" do
        workflow = TestWorkflow.new(run)
        expect(workflow).to receive(:log_to_rails).with(
          Logger::INFO,
          "test message"
        )
        workflow.log("test message")
      end
    end

    context "with logging disabled" do
      it "skips logging in test env" do
        workflow = TestWorkflow.new(run)
        expect(workflow).not_to receive(:log_to_rails)
        workflow.log("test message")
      end
    end

    it "logs to rails" do
      workflow = TestWorkflow.new(run)
      workflow.log_to_rails Logger::Severity::DEBUG, "hello"
    end
  end

  describe "RigidWorkflow::Activity#perform" do
    let(:step) do
      RigidWorkflow::Step.create!(
        workflow_run: run,
        step_name: "test_step",
        activity_class: "TestWorkflows::TestActivity",
        status: :pending
      )
    end

    context "with logging enabled" do
      before { RigidWorkflow.config.logging = true }

      after { RigidWorkflow.config.logging = false }

      it "raises for unimplemented perform" do
        activity = RigidWorkflow::Activity.new(step)
        expect { activity.perform }.to raise_error(NotImplementedError)
      end
    end

    context "with logging disabled" do
      it "allows abstract perform in test env" do
        activity = RigidWorkflow::Activity.new(step)
        expect { activity.perform }.not_to raise_error
      end
    end
  end

  describe "RigidWorkflow::Activity#log" do
    let(:step) do
      RigidWorkflow::Step.create!(
        workflow_run: run,
        step_name: "test_step",
        activity_class: "TestWorkflows::TestActivity",
        status: :pending
      )
    end

    context "with logging enabled" do
      before { RigidWorkflow.config.logging = true }

      after { RigidWorkflow.config.logging = false }

      it "logs messages when logging is enabled" do
        activity = TestWorkflows::TestActivity.new(step)
        expect { activity.log("test") }.not_to raise_error
      end
    end
  end

  describe "RigidWorkflow::Activity.force_async" do
    it "sets force_async? class attribute" do
      expect(TestWorkflows::TestActivity.force_async?).to be false
      expect(TestWorkflows::SlowActivity.force_async?).to be false

      TestWorkflows::TestActivity.force_async(true)
      expect(TestWorkflows::TestActivity.force_async?).to be true
      expect(TestWorkflows::SlowActivity.force_async?).to be false

      TestWorkflows::TestActivity.force_async(false)
      TestWorkflows::SlowActivity.force_async(true)
      expect(TestWorkflows::TestActivity.force_async?).to be false
      expect(TestWorkflows::SlowActivity.force_async?).to be true
    end
  end

  describe "RigidWorkflow::StepResult" do
    it "reports success? correctly" do
      result = RigidWorkflow::StepResult.new("completed")
      expect(result.success?).to be true
      expect(RigidWorkflow::StepResult.new("failed").success?).to be false
    end

    it "reports failure? correctly" do
      expect(RigidWorkflow::StepResult.new("failed").failure?).to be true
      expect(RigidWorkflow::StepResult.new("completed").failure?).to be false
    end

    it "access output via bracket notation" do
      result = RigidWorkflow::StepResult.new("completed", { foo: "bar" })
      expect(result[:foo]).to eq("bar")
    end

    it "converts to hash" do
      result = RigidWorkflow::StepResult.new("completed", { foo: "bar" })
      expect(result.to_h).to eq({ "foo" => "bar" })
    end

    it "handles nil output gracefully" do
      result = RigidWorkflow::StepResult.new("completed", nil)
      expect(result.success?).to be true
    end
  end
end
