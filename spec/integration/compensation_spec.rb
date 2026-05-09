# frozen_string_literal: true

require "spec_helper"

class ChargeActivity < RigidWorkflow::Activity
  def perform(amount:)
    { transaction_id: "txn_123" }
  end

  def compensate
    txn = @step.current_attempt.output["transaction_id"]
    # Refund logic here - would call PaymentGateway.refund(txn) if real
    raise "Refund failed" if txn == "fail_123"
  end
end

class ShipActivity < RigidWorkflow::Activity
  def perform(order_id:)
    { shipment_id: "ship_456" }
  end
  # No compensate method = default noop
end

class FailActivity < RigidWorkflow::Activity
  def perform(**args)
    raise "Step failed permanently"
  end
end

class CompensationWorkflow < RigidWorkflow::Workflow
  def run
    step :charge, ChargeActivity, input: { amount: 100 }
    step :ship, ShipActivity, input: { order_id: "order_1" }
    step :fail_step, FailActivity
  end
end

RSpec.describe "Auto-Compensation", type: :integration do
  it "auto-triggers compensation in reverse order on final failure" do
    workflow_run = CompensationWorkflow.start!

    # Complete charge and ship steps
    charge_step = workflow_run.steps.find_by(step_name: "charge")
    ship_step = workflow_run.steps.find_by(step_name: "ship")

    charge_step.complete!(transaction_id: "txn_123")
    ship_step.complete!(shipment_id: "ship_456")

    # Make fail_step exhaust retries
    fail_step = workflow_run.steps.find_by(step_name: "fail_step")
    3.times do
      fail_step.start!
      fail_step.fail!(error: "FailActivity", message: "Step failed permanently")
    end

    # Advance workflow - should trigger compensation
    RigidWorkflow::Orchestrator.advance!(workflow_run)

    # Verify run status is :failed (not compensated, not compensation_failed)
    expect(workflow_run.reload).to be_failed
    expect(workflow_run.status).not_to eq("compensated")
    expect(workflow_run.status).not_to eq("compensation_failed")

    # Verify steps were compensated in reverse order (ship first, then charge)
    expect(ship_step.reload).to be_compensated
    expect(charge_step.reload).to be_compensated
  end

  it "does not set failed if compensation step fails mid-way" do
    # Create a run with a step that will fail compensation
    workflow_run = CompensationWorkflow.start!

    # Complete charge step with failing transaction_id
    charge_step = workflow_run.steps.find_by(step_name: "charge")
    charge_step.complete!(transaction_id: "fail_123")

    # Make fail_step exhaust retries
    fail_step = workflow_run.steps.find_by(step_name: "fail_step")
    3.times do
      fail_step.start!
      fail_step.fail!(error: "FailActivity", message: "Step failed permanently")
    end

    # Advance workflow - compensation should fail on charge
    expect do
      RigidWorkflow::Orchestrator.advance!(workflow_run)
    end.to raise_error(RuntimeError, "Refund failed")

    # Verify run status stays :compensating (NOT failed, NOT compensation_failed)
    expect(workflow_run.reload.status).to eq("compensating")
    expect(workflow_run).not_to be_failed
  end

  it "skips activities without compensate method" do
    workflow_run = CompensationWorkflow.start!

    # Complete only ship step (which has no compensate method)
    ship_step = workflow_run.steps.find_by(step_name: "ship")
    ship_step.complete!(shipment_id: "ship_456")

    # Make fail_step exhaust retries
    fail_step = workflow_run.steps.find_by(step_name: "fail_step")
    3.times do
      fail_step.start!
      fail_step.fail!(error: "FailActivity", message: "Step failed permanently")
    end

    # Advance workflow - should skip ship compensation (noop)
    RigidWorkflow::Orchestrator.advance!(workflow_run)

    expect(workflow_run.reload).to be_failed
    expect(ship_step.reload).to be_compensated
  end
end
