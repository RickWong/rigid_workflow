# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Signal do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }
  let(:signal) { RigidWorkflow::Signal.create!(workflow_run: run, name: "test_signal") }

  it "generates a uuid" do
    expect(signal.id).not_to be_nil
  end

  describe "scopes" do
    it "has pending, received, expired, canceled scopes" do
      pending_signal = RigidWorkflow::Signal.create!(workflow_run: run, name: "pending")
      received_signal = RigidWorkflow::Signal.create!(workflow_run: run, name: "received", received_at: Time.current)
      canceled_signal = RigidWorkflow::Signal.create!(workflow_run: run, name: "canceled", canceled_at: Time.current)
      expired_signal = RigidWorkflow::Signal.create!(workflow_run: run, name: "expired", expires_at: Time.current - 1.hour)

      expect(RigidWorkflow::Signal.pending).to include(pending_signal)
      expect(RigidWorkflow::Signal.received).to include(received_signal)
      expect(RigidWorkflow::Signal.canceled).to include(canceled_signal)
      expect(RigidWorkflow::Signal.expired).to include(expired_signal)
    end
  end

  describe "#received? / #expired?" do
    it "checks received and expired status" do
      expect(signal).not_to be_received
      expect(signal).not_to be_expired
      
      signal.update!(received_at: Time.current)
      expect(signal).to be_received

      signal.update!(received_at: nil, expires_at: Time.current - 1.minute)
      expect(signal).to be_expired
    end
  end

  describe ".process!" do
    it "processes a signal" do
      expect(RigidWorkflow::Orchestrator).to receive(:schedule).with(run)
      RigidWorkflow::Signal.process!(signal, { "data" => "test" })
      
      expect(signal.reload).to be_received
      expect(signal.payload).to eq({"data" => "test"})
    end
  end

  describe ".process_signal" do
    it "processes a signal by id" do
      expect(RigidWorkflow::Orchestrator).to receive(:schedule).with(run)
      result = RigidWorkflow::Signal.process_signal(signal.id)
      
      expect(result).to be true
      expect(signal.reload).to be_received
    end
  end
end
