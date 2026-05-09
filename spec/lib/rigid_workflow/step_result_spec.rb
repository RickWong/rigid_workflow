# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::StepResult do
  describe "#success? / #failure?" do
    it "identifies success and failure" do
      success = RigidWorkflow::StepResult.new(:completed, { "key" => "value" })
      expect(success).to be_success
      expect(success).not_to be_failure
      expect(success["key"]).to eq("value")
      expect(success.to_h).to eq({ "key" => "value" })
      
      failure = RigidWorkflow::StepResult.new(:failed, { "error" => "oops" })
      expect(failure).not_to be_success
      expect(failure).to be_failure
    end
  end
end
