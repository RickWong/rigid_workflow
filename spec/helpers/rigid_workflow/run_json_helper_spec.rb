# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::RunsHelper do
  include RigidWorkflow::RunsHelper

  let(:run) do
    RigidWorkflow::Run.create!(
      workflow_class: "TestWorkflow",
      params: {
        foo: "bar"
      },
      memory: {
        baz: "qux"
      }
    )
  end
  let!(:step) do
    s =
      run.steps.create!(
        step_name: "test_step",
        activity_class: "TestActivity",
        status: :completed
      )
    s.attempts.create!(
      attempt_number: 1,
      status: :completed,
      output: {
        result: "ok"
      },
      finished_at: Time.current
    )
    s
  end
  let!(:signal) do
    run.signals.create!(
      name: "test_signal",
      payload: {
        sig: "val"
      },
      received_at: Time.current
    )
  end

  describe "#run_to_json" do
    it "returns a comprehensive hash of the run" do
      json = run_to_json(run)

      expect(json[:workflow][:id]).to eq(run.id)
      expect(json[:workflow][:workflow_class]).to eq("TestWorkflow")
      expect(json[:workflow][:params]).to eq({ "foo" => "bar" })
      expect(json[:workflow][:memory]).to eq({ "baz" => "qux" })

      expect(json[:steps].size).to eq(1)
      expect(json[:steps].first[:step_name]).to eq("test_step")
      expect(json[:steps].first[:output]).to eq({ "result" => "ok" })

      expect(json[:signals].size).to eq(1)
      expect(json[:signals].first[:name]).to eq("test_signal")
      expect(json[:signals].first[:payload]).to eq({ "sig" => "val" })
      expect(json[:signals].first[:received_at]).not_to be_nil
    end
  end
end
