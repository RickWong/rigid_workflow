# frozen_string_literal: true

require "spec_helper"

class InterpreterStepOneActivity < RigidWorkflow::Activity
  def perform(**)
    log "InterpreterStepOneActivity"
  end
end

class InterpreterStepTwoActivity < RigidWorkflow::Activity
end

class InterpreterWorkflow < RigidWorkflow::Workflow
  def run
    step :start, InterpreterStepOneActivity
    log "Hello"

    if @params[:decision] == "yes"
      step :yes_path, InterpreterStepTwoActivity
    else
      step :no_path, InterpreterStepOneActivity
    end
  end
end

RSpec.describe "Interpreter Workflow", type: :integration do
  before do
    RigidWorkflow::Run.delete_all
    RigidWorkflow::Step.delete_all
    RigidWorkflow::Signal.delete_all
  end

  it "sequential and conditional logic", :no_perform_enqueued do
    run =
      RigidWorkflow::Run.create!(
        workflow_class: "InterpreterWorkflow",
        params: {
          decision: "yes"
        }
      )
    run.start!

    RigidWorkflow::Orchestrator.advance!(run)

    start_run = run.steps.reload.find_by(step_name: "start")
    expect(start_run).not_to be_nil

    start_run.complete!
    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    yes_run = run.steps.reload.find_by(step_name: "yes_path")
    expect(yes_run).not_to be_nil
  end

  it "executes else branch when condition is false", :no_perform_enqueued do
    run =
      RigidWorkflow::Run.create!(
        workflow_class: "InterpreterWorkflow",
        params: {
          decision: "no"
        }
      )
    run.start!

    RigidWorkflow::Orchestrator.advance!(run)

    start_run = run.steps.reload.find_by(step_name: "start")
    start_run.complete!
    RigidWorkflow::Orchestrator.advance!(run)
    run.reload

    no_path = run.steps.reload.find_by(step_name: "no_path")
    expect(no_path).not_to be_nil
    expect(run.steps.find_by(step_name: "yes_path")).to be_nil
  end
end
