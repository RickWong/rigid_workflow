# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Run do
  describe ".filter_runs" do
    let!(:run1) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :completed,
        created_at: 1.day.ago
      )
    end
    let!(:run2) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :running,
        created_at: 2.days.ago
      )
    end
    let!(:run3) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow2",
        status: :pending,
        created_at: 8.days.ago
      )
    end
    let!(:old_run) do
      RigidWorkflow::Run.create!(
        workflow_class: "TestWorkflow",
        status: :completed,
        created_at: 5.weeks.ago
      )
    end

    it "filters by status" do
      result = RigidWorkflow::Run.filter_runs([:completed])
      expect(result).to include(run1)
      expect(result).not_to include(run2)
    end

    it "filters by workflow_class" do
      result =
        RigidWorkflow::Run.filter_runs(nil, workflow_class: "TestWorkflow")
      expect(result).to include(run1, run2)
      expect(result).not_to include(run3)
    end

    it "filters by both status and workflow_class" do
      result =
        RigidWorkflow::Run.filter_runs(
          [:completed],
          workflow_class: "TestWorkflow"
        )
      expect(result).to include(run1)
      expect(result).not_to include(run2, run3)
    end

    it "excludes old runs outside time range" do
      result = RigidWorkflow::Run.filter_runs
      expect(result).not_to include(old_run)
    end

    it "orders by created_at descending" do
      result = RigidWorkflow::Run.filter_runs
      expect(result.first).to eq(run1)
    end
  end
end
