# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow::IdGenerator do
  describe ".valid_uuid?" do
    context "with nil" do
      it "returns false" do
        expect(RigidWorkflow::IdGenerator.valid_uuid?(nil)).to be false
      end
    end

    context "with empty string" do
      it "returns false" do
        expect(RigidWorkflow::IdGenerator.valid_uuid?("")).to be false
      end
    end

    context "with valid UUID v7" do
      it "returns true" do
        expect(
          RigidWorkflow::IdGenerator.valid_uuid?(
            "0192de11-e752-7d69-8197-9efc02c84f98"
          )
        ).to be true
      end
    end

    context "with invalid format" do
      it "returns false" do
        expect(RigidWorkflow::IdGenerator.valid_uuid?("not-a-uuid")).to be false
      end
    end
  end

  describe ".uuid_v7" do
    it "generates a valid UUID v7" do
      uuid = RigidWorkflow::IdGenerator.uuid_v7
      expect(RigidWorkflow::IdGenerator.valid_uuid?(uuid)).to be true
    end
  end
end
