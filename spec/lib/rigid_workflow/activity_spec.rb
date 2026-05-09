# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::Activity do
  let(:run) { RigidWorkflow::Run.create!(workflow_class: "TestWorkflow") }
  let(:step) { run.steps.create!(step_name: "a", activity_class: "TestActivity") }
  let(:activity) { described_class.new(step) }

  describe ".force_async" do
    it "sets configuration" do
      described_class.force_async(true)
      expect(described_class.force_async?).to be true
      
      described_class.force_async(false)
      expect(described_class.force_async?).to be false
    end
  end

  describe "#perform" do
    it "raises NotImplementedError" do
      expect { activity.perform }.to raise_error(NotImplementedError)
    end
  end

  describe "#compensate" do
    it "does nothing by default" do
      expect { activity.compensate }.not_to raise_error
    end
  end

  describe "#log" do
    it "logs" do
      RigidWorkflow.configure { |c| c.logging = true }
      expect(Rails.logger).to receive(:log).with(Logger::INFO, /\[#{run.id.to_s[0..12]}\]\[a\] test/)
      activity.log("test")
      RigidWorkflow.configure { |c| c.logging = false }
    end
  end
end
