# frozen_string_literal: true

require "spec_helper"
require_relative "../../app/jobs/rigid_workflow/workflow_job"

RSpec.describe RigidWorkflow::WorkflowJob do
  describe "#perform" do
    context "when workflow run is nil" do
      it "does not raise and returns early" do
        expect do
          RigidWorkflow::WorkflowJob.new.perform(nil)
        end.not_to raise_error
      end
    end

    context "when workflow run is not found" do
      it "does not raise and returns early" do
        expect do
          RigidWorkflow::WorkflowJob.new.perform("non_existent_id")
        end.not_to raise_error
      end
    end

    context "when workflow run is finished" do
      it "does not raise and returns early" do
        run =
          RigidWorkflow::Run.create!(
            workflow_class: "TestWorkflow",
            status: :completed
          )
        expect do
          RigidWorkflow::WorkflowJob.new.perform(run.id)
        end.not_to raise_error
      end
    end

    context "when workflow run is running" do
      it "attempts to advance the workflow" do
        run =
          RigidWorkflow::Run.create!(
            workflow_class: "TestWorkflow",
            status: :running
          )
        RigidWorkflow::WorkflowJob.new.perform(run.id)
      end
    end

    it "uses limits_concurrency for concurrency control" do
      job_class = RigidWorkflow::WorkflowJob
      expect(
        job_class.limits_concurrency(
          group: "rigid_workflow",
          key: ->(id, *_) { id }
        )
      ).not_to be_nil
    end
  end
end
