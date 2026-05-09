# frozen_string_literal: true

require "spec_helper"

RSpec.describe "UserOnboardingScenario", type: :integration do
  def advance_workflow(run)
    RigidWorkflow::Orchestrator.advance!(run)
  end

  it "onboarding workflow with trial tier starts correctly" do
    run = UserOnboardingScenario.start!({ user_id: "user-123", tier: "trial" })

    advance_workflow(run)
    run.reload

    expect(
      run.steps.find_by(step_name: "send_welcome_email", status: "completed")
    ).not_to be_nil

    advance_workflow(run)
    run.reload

    expect(run.steps.find_by(step_name: "provision_sandbox")).not_to be_nil
  end

  it "onboarding workflow with free tier skips sandbox" do
    run = UserOnboardingScenario.start!({ user_id: "user-456", tier: "free" })

    advance_workflow(run)
    run.reload

    expect(
      run.steps.find_by(step_name: "send_welcome_email", status: "completed")
    ).not_to be_nil

    advance_workflow(run)
    run.reload

    expect(run.steps.find_by(step_name: "provision_sandbox")).to be_nil
    expect(
      run.steps.find_by(step_name: "send_onboarding_complete")
    ).not_to be_nil
  end
end

RSpec.describe "ContentModerationScenario", type: :integration do
  def advance_workflow(run)
    RigidWorkflow::Orchestrator.advance!(run)
  end

  it "clean content has high confidence score" do
    run =
      ContentModerationScenario.start!(
        { content: "This is completely fine content" }
      )

    advance_workflow(run)
    run.reload

    ai_scan = run.steps.find_by(step_name: "ai_scan")
    expect(ai_scan).not_to be_nil
    expect(ai_scan.status).to eq "completed"
    expect(ai_scan.output["confidence"]).to be > 0.9
  end

  it "suspicious content has low confidence score" do
    run =
      ContentModerationScenario.start!({ content: "suspicious content here" })

    advance_workflow(run)
    run.reload

    ai_scan = run.steps.find_by(step_name: "ai_scan")
    expect(ai_scan).not_to be_nil
    expect(ai_scan.output["confidence"]).to be < 0.9
  end
end

RSpec.describe "OrderFulfillmentScenario", type: :integration do
  def advance_workflow(run)
    RigidWorkflow::Orchestrator.advance!(run)
  end

  it "successful order fulfillment" do
    run =
      OrderFulfillmentScenario.start!(
        {
          order_id: "ORD-001",
          items: [{ sku: "ITEM-1", quantity: 2 }],
          amount: 99.99,
          address: "123 Main St"
        }
      )

    advance_workflow(run)
    run.reload

    inventory_step = run.steps.find_by(step_name: "reserve_inventory")
    expect(inventory_step).not_to be_nil
    expect(inventory_step.status).to eq "completed"

    advance_workflow(run)
    run.reload

    payment_step = run.steps.find_by(step_name: "charge_payment")
    expect(payment_step).not_to be_nil
    expect(payment_step.status).to eq "completed"

    advance_workflow(run)
    run.reload

    expect(run.steps.find_by(step_name: "generate_shipping")).not_to be_nil
    expect(run.steps.find_by(step_name: "confirm_order")).not_to be_nil
  end

  it "workflow captures inventory reservation" do
    run =
      OrderFulfillmentScenario.start!(
        {
          order_id: "ORD-002",
          items: [{ sku: "ITEM-2", quantity: 1 }],
          amount: 199.99
        }
      )

    advance_workflow(run)
    run.reload

    inventory_step = run.steps.find_by(step_name: "reserve_inventory")
    expect(inventory_step).not_to be_nil
    expect(inventory_step.output["reservation_id"]).not_to be_nil
  end
end

RSpec.describe "VideoProcessingScenario", type: :integration do
  def advance_workflow(run)
    RigidWorkflow::Orchestrator.advance!(run)
  end

  it "parallel transcoding starts all quality variants", :no_perform_enqueued do
    run = VideoProcessingScenario.start!({ video_id: "vid-001" })

    advance_workflow(run)
    run.reload

    metadata_step = run.steps.find_by(step_name: "extract_metadata")
    expect(metadata_step).not_to be_nil
    expect(metadata_step.status).to eq "completed"

    advance_workflow(run)
    run.reload

    transcoding_steps = run.steps.where("step_name LIKE ?", "transcode_%")
    expect(transcoding_steps.count).to eq 3

    quality_1080 = transcoding_steps.find { |s| s.step_name.include?("1080p") }
    quality_720 = transcoding_steps.find { |s| s.step_name.include?("720p") }
    quality_480 = transcoding_steps.find { |s| s.step_name.include?("480p") }

    expect(quality_1080).not_to be_nil
    expect(quality_720).not_to be_nil
    expect(quality_480).not_to be_nil
  end
end

RSpec.describe "EmployeeOffboardingScenario", type: :integration do
  def advance_workflow(run)
    RigidWorkflow::Orchestrator.advance!(run)
  end

  def complete_all_pending_steps(run)
    loop do
      pending = run.steps.pending.to_a
      break if pending.empty?

      pending.each(&:complete!)
      advance_workflow(run)
      run.reload
    end
  end

  it "complete offboarding flow" do
    run =
      EmployeeOffboardingScenario.start!(
        { employee_id: "emp-001", manager_id: "mgr-001", pto_days: 10 }
      )

    advance_workflow(run)
    run.reload

    expect(
      run.steps.find_by(
        step_name: "schedule_exit_interview",
        status: "completed"
      )
    ).not_to be_nil

    advance_workflow(run)
    run.reload

    expect(run.steps.find_by(step_name: "disable_accounts")).not_to be_nil

    complete_all_pending_steps(run)
    run.reload

    steps = run.steps.pluck(:step_name)
    expect(steps).to include("schedule_exit_interview")
    expect(steps).to include("disable_accounts")
    expect(steps).to include("transfer_documents")
    expect(steps).to include("transfer_projects")
    expect(steps).to include("revoke_access")
    expect(steps).to include("process_final_paycheck")
    expect(steps).to include("archive_account")
  end

  it "steps execute in order" do
    run =
      EmployeeOffboardingScenario.start!(
        { employee_id: "emp-002", manager_id: "mgr-002", pto_days: 15 }
      )

    advance_workflow(run)
    run.reload

    exit_interview = run.steps.find_by(step_name: "schedule_exit_interview")
    expect(exit_interview.status).to eq "completed"

    advance_workflow(run)
    run.reload

    disable_accounts = run.steps.find_by(step_name: "disable_accounts")
    expect(disable_accounts.status).to eq "completed"

    advance_workflow(run)
    run.reload

    transfer_docs = run.steps.find_by(step_name: "transfer_documents")
    expect(transfer_docs.status).to eq "completed"
  end

  it "activity receives correct input" do
    run =
      EmployeeOffboardingScenario.start!(
        { employee_id: "emp-003", manager_id: "mgr-003", pto_days: 5 }
      )

    advance_workflow(run)
    run.reload

    exit_interview = run.steps.find_by(step_name: "schedule_exit_interview")
    expect(exit_interview.input["employee_id"]).to eq "emp-003"

    advance_workflow(run)
    run.reload

    disable_accounts = run.steps.find_by(step_name: "disable_accounts")
    expect(disable_accounts.input["employee_id"]).to eq "emp-003"
    expect(disable_accounts.input["services"]).to eq %w[google github aws vpn]
  end
end
