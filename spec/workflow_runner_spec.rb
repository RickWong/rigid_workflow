# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::WorkflowRunner do
  let(:run) do
    RigidWorkflow::Run.create!(
      workflow_class: "TestWorkflow",
      params: {
        test: true
      }
    )
  end

  it "requires run to be implemented" do
    class BadWorkflow < RigidWorkflow::Workflow
    end
    expect { BadWorkflow.start!() }.to raise_error(NotImplementedError)
  end

  describe "#step" do
    it "creates a step record" do
      runner = RigidWorkflow::WorkflowRunner.new(run)
      result = nil

      runner.run { result = step(:test, TestWorkflows::TestActivity) }

      expect(run.steps.last.step_name).to eq "test"
      expect(result).to be_success
    end

    it "handles memoized values" do
      runner = RigidWorkflow::WorkflowRunner.new(run)
      counter = 0

      runner.run { 3.times { memo(:counter) { counter += 1 } } }

      expect(counter).to eq 1
    end

    it "raises if step name is used twice" do
      runner = RigidWorkflow::WorkflowRunner.new(run)
      expect {
        runner.run do
          step(:same, TestWorkflows::TestActivity)
          step(:same, TestWorkflows::TestActivity)
        end
      }.to raise_error(RigidWorkflow::DuplicateNameError)
    end

    it "fails the workflow on step failure if max attempts reached" do
      expect {
        runner = RigidWorkflow::WorkflowRunner.new(run)
        runner.run do
          step(:throws, TestWorkflows::FailingActivity, max_attempts: 2)
        end
      }.to throw_symbol(:suspend)
      expect(run.steps.last).to be_enqueued
      expect(run.steps.last.attempt_count).to eq(2)

      expect {
        runner = RigidWorkflow::WorkflowRunner.new(run)
        runner.run do
          step(:fails, TestWorkflows::FailingActivity, max_attempts: 1)
        end
      }.to raise_error(RigidWorkflow::ActivityFailedError)
      expect(run.steps.last).to be_failed
      expect(run.steps.last.attempt_count).to eq(1)
    end

    it "retries a failed step when attempts remain on resume" do
      step =
        run.steps.create!(
          step_name: "resume_test",
          activity_class: "TestWorkflows::FailingActivity",
          status: :failed,
          max_attempts: 3
        )
      # Create attempt for the failed step
      step.attempts.create!(
        attempt_number: 1,
        status: :failed,
        failed_at: Time.current,
        error_details: {
          error: "test"
        }
      )

      runner = RigidWorkflow::WorkflowRunner.new(run)
      expect {
        runner.run { step(:resume_test, TestWorkflows::FailingActivity) }
      }.to throw_symbol(:suspend)

      step.reload
      expect(step).to be_enqueued
      expect(step.attempt_count).to eq(2)
      expect(step.scheduled_at).to be > Time.current
    end

    it "raises error when resuming failed step with no attempts left" do
      step =
        run.steps.create!(
          step_name: "exhausted_test",
          activity_class: "TestWorkflows::FailingActivity",
          status: :failed,
          max_attempts: 3
        )
      # Create all 3 attempts
      (1..3).each do |n|
        step.attempts.create!(
          attempt_number: n,
          status: :failed,
          failed_at: Time.current
        )
      end

      runner = RigidWorkflow::WorkflowRunner.new(run)
      expect {
        runner.run { step(:exhausted_test, TestWorkflows::FailingActivity) }
      }.to raise_error(RigidWorkflow::ActivityFailedError)
    end

    it "creates new attempt when retry job executes", :no_perform_enqueued do
      # Create a step with a failed attempt
      step =
        run.steps.create!(
          step_name: "retry_job_test",
          activity_class: "TestWorkflows::TestActivity",
          status: :enqueued,
          max_attempts: 3
        )
      step.attempts.create!(
        attempt_number: 1,
        status: :failed,
        failed_at: Time.current,
        error_details: {
          error: "test"
        }
      )

      # Simulate what happens when the retry job runs
      # The job calls Step.execute_activity which calls step.start!
      # which creates a new attempt
      expect {
        RigidWorkflow::Step.execute_activity(step.id)
      }.not_to raise_error

      step.reload
      expect(step.attempts.count).to eq(2)
      expect(step.attempts.last.attempt_number).to eq(2)
      expect(step.attempts.last.status).to eq("completed")
      expect(step).to be_completed
    end
  end

  describe "#parallel" do
    it "runs steps in parallel", :no_perform_enqueued do
      runner = RigidWorkflow::WorkflowRunner.new(run)

      catch(:suspend) do
        runner.run do
          parallel :test do
            step(:a, RigidWorkflow::Activity)
            step(:b, RigidWorkflow::Activity)
            step(:c, RigidWorkflow::Activity)
          end
        end
      end

      expect(run.steps.reload.count).to eq 3
    end

    it "can not run inside another parallel block", :no_perform_enqueued do
      runner = RigidWorkflow::WorkflowRunner.new(run)

      expect {
        runner.run do
          parallel :test do
            parallel :test2 do
              step(:a, TestWorkflows::SlowActivity)
              step(:b, TestWorkflows::SlowActivity)
              step(:c, TestWorkflows::SlowActivity)
            end
          end
        end
      }.to raise_error(RigidWorkflow::NestedBlockError)
    end

    it "runs all steps even if some need retry", :no_perform_enqueued do
      expect {
        runner = RigidWorkflow::WorkflowRunner.new(run)
        runner.run do
          parallel :test do
            step(:throws, TestWorkflows::FailingActivity, max_attempts: 2)
            step(:act, RigidWorkflow::Activity)
          end
        end
      }.to throw_symbol(:suspend)
      expect(run.steps.count).to eq 2
    end
  end

  describe "#race" do
    it "can not run inside another race block", :no_perform_enqueued do
      runner = RigidWorkflow::WorkflowRunner.new(run)

      expect {
        runner.run do
          race :test do
            race :test2 do
              step(:a, TestWorkflows::SlowActivity)
              step(:b, TestWorkflows::SlowActivity)
              step(:c, TestWorkflows::SlowActivity)
            end
          end
        end
      }.to raise_error(RigidWorkflow::NestedBlockError)
    end

    it "runs all steps even if some need retry", :no_perform_enqueued do
      expect {
        runner = RigidWorkflow::WorkflowRunner.new(run)
        runner.run do
          race :test do
            step(:throws, TestWorkflows::FailingActivity, max_attempts: 2)
            step(:act, RigidWorkflow::Activity)
          end
        end
      }.to throw_symbol(:suspend)
      expect(run.steps.count).to eq 2
    end
  end
end
