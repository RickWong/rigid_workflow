# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Run do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }

  describe "state transitions" do
    it "initial status is pending" do
      expect(run).to be_pending
    end

    it "can transition from pending to running" do
      run.start!
      expect(run).to be_running
    end

    it "can transition from running to completed" do
      run.update!(status: "running")
      run.finish!
      expect(run).to be_completed
      expect(run.finished_at).not_to be_nil
    end

    it "can transition from running to failed" do
      run.update!(status: "running")
      run.fail!
      expect(run).to be_failed
    end

    it "can be canceled" do
      run.start!
      run.cancel!
      expect(run).to be_failed
    end

    it "marks open steps as failed and instruments notification on cancel" do
      run.start!
      step_a =
        run.steps.create!(
          step_name: "a",
          activity_class: "ParallelActivityA",
          status: "running"
        )
      step_a.attempts.create!(
        attempt_number: 1,
        status: :running,
        started_at: Time.current
      )
      step_b =
        run.steps.create!(
          step_name: "b",
          activity_class: "ParallelActivityB",
          status: "pending"
        )

      received = []
      subscription = RigidWorkflow.on("step.canceled") { |p| received << p }

      run.cancel!

      expect(run.reload).to be_failed
      step_a = run.steps.find_by(step_name: "a").reload
      expect(step_a).to be_failed
      expect(step_a.current_attempt&.error_details["message"]).to eq("canceled")
      step_b = run.steps.find_by(step_name: "b").reload
      expect(step_b).to be_failed
      expect(received.size).to eq(2)
      expect(received.map { |p| p[:run_id] }.uniq).to eq([run.id])

      ActiveSupport::Notifications.unsubscribe(subscription)
    end

  end

  it "is read_only?" do
    run.status = :completed
    expect(run).to be_completed
    expect(run).to be_read_only

    run.status = :running
    expect(run).not_to be_read_only
  end

  it "has a duration" do
    run.finished_at = nil
    expect(run.duration).to be_nil

    run.started_at = Time.current - 1.second
    run.finished_at = run.started_at + 1.second
    expect(run.duration).to eq 1.second
  end

  describe ".bulk_apply" do
    let(:run1) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :failed
      )
    end
    let(:run2) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :failed
      )
    end
    let(:run3) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :completed
      )
    end

    it "retries multiple failed runs", :no_perform_enqueued do
      results = RigidWorkflow::Run.bulk_apply([run1.id, run2.id], :retry)

      expect(results[:success].size).to eq(2)
      expect(run1.reload).to be_running
      expect(run2.reload).to be_running
    end

    it "resets failed steps to pending on retry" do
      # Create a step with a failed attempt
      step =
        run1.steps.create!(
          step_name: "retry_test",
          activity_class: "TestActivity",
          status: :failed,
          max_attempts: 3
        )
      step.attempts.create!(
        attempt_number: 1,
        status: :failed,
        failed_at: Time.current
      )

      run1.update!(status: :failed)
      expect(step.attempts.count).to eq(1)

      results = RigidWorkflow::Run.bulk_apply([run1.id], :retry)

      expect(results[:success].size).to eq(1)
      step.reload
      expect(step).to be_pending
      # Attempt count stays the same — new attempt is created
      # when the ActivityJob runs and calls Step#start!
      expect(step.attempts.count).to eq(1)
    end

    it "cancels multiple runs", :no_perform_enqueued do
      run1.update!(status: :running)
      run2.update!(status: :running)

      results = RigidWorkflow::Run.bulk_apply([run1.id, run2.id], :cancel)

      expect(results[:success].size).to eq(2)
      expect(run1.reload).to be_failed
      expect(run2.reload).to be_failed
    end

    it "handles failures gracefully", :no_perform_enqueued do
      results = RigidWorkflow::Run.bulk_apply([run1.id, run3.id], :retry)

      expect(results[:success].size).to eq(1)
      expect(results[:failed].size).to eq(1)
      expect(results[:failed].first[:id]).to eq(run3.id)
    end
  end
end
