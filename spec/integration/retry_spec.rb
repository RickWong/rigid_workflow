# frozen_string_literal: true

require "spec_helper"

RSpec.describe "workflow retry", type: :integration do
  before do
    RigidWorkflow.configure do |config|
      config.max_attempts = 1
    end
  end

  it "schedules an ActivityJob for a pending step when the workflow advances after retry!", :no_perform_enqueued do
    run = RigidWorkflow::Run.create!(
      workflow_class: "TestWorkflow",
      status: :failed
    )
    step = run.steps.create!(
      step_name: "simple",
      activity_class: "TestWorkflows::TestActivity",
      status: :failed,
      max_attempts: 3,
      input: { message: "Hello" }
    )
    step.attempts.create!(
      attempt_number: 1,
      status: :failed,
      failed_at: Time.current
    )

    expect(run).to be_failed
    expect(step.reload).to be_failed

    # retry! resets the run to :running and step to :pending,
    # and enqueues a WorkflowJob (but does NOT enqueue an ActivityJob directly)
    run.retry!

    expect(run.reload).to be_running
    step.reload
    expect(step).to be_pending
    expect(step.attempts.count).to eq(1)

    # Perform the WorkflowJob — this runs Orchestrator.advance!
    # which re-runs the workflow DSL. The runner finds the pending step
    # and schedules an ActivityJob.
    expect {
      RigidWorkflow::WorkflowJob.perform_now(run.id)
    }.to change {
      ActiveJob::Base.queue_adapter.enqueued_jobs.size
    }.by(1)

    # The ActivityJob is now enqueued — perform it
    step_id = ActiveJob::Base.queue_adapter.enqueued_jobs.last[:args].first
    RigidWorkflow::ActivityJob.perform_now(step_id)

    step.reload
    expect(step).to be_completed
    expect(step.attempts.count).to eq(2)
    expect(step.attempts.last).to be_completed
    expect(step.output).to eq({ "message" => "Hello", "performed" => true })

    # The step completion enqueues another WorkflowJob to advance the workflow
    expect {
      RigidWorkflow::WorkflowJob.perform_now(run.id)
    }.not_to raise_error

    expect(run.reload).to be_completed
  end

  it "schedules an ActivityJob for a pending step that fails on retry", :no_perform_enqueued do
    run = RigidWorkflow::Run.create!(
      workflow_class: "TestWorkflow",
      status: :failed
    )
    step = run.steps.create!(
      step_name: "simple",
      activity_class: "TestWorkflows::FailingActivity",
      status: :failed,
      max_attempts: 2,
      input: { message: "Hello" }
    )
    step.attempts.create!(
      attempt_number: 1,
      status: :failed,
      failed_at: Time.current
    )

    expect(run).to be_failed
    expect(step.reload).to be_failed

    run.retry!

    expect(run.reload).to be_running
    step.reload
    expect(step).to be_pending
    expect(step.attempts.count).to eq(1)

    # WorkflowJob schedules the ActivityJob for the pending step
    expect {
      RigidWorkflow::WorkflowJob.perform_now(run.id)
    }.to change {
      ActiveJob::Base.queue_adapter.enqueued_jobs.size
    }.by(1)

    # ActivityJob runs — the activity fails, error propagates up
    step_id = ActiveJob::Base.queue_adapter.enqueued_jobs.last[:args].first
    expect {
      RigidWorkflow::ActivityJob.perform_now(step_id)
    }.to raise_error(RuntimeError)

    step.reload
    expect(step).to be_failed
    expect(step.attempts.count).to eq(2)
    expect(step.attempts.last).to be_failed

    # The step failure enqueues a WorkflowJob to advance.
    # When it runs, the DSL runner finds the step failed with
    # attempts exhausted (2 of 2). The orchestrator attempts
    # compensation (a no-op since no steps completed) and
    # marks the run as failed.
    expect {
      RigidWorkflow::WorkflowJob.perform_now(run.id)
    }.not_to raise_error

    expect(run.reload).to be_failed
  end
end
