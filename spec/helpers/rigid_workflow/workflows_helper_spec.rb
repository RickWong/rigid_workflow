# frozen_string_literal: true

require "spec_helper"

require_relative "../../../app/helpers/rigid_workflow/workflows_helper"

RSpec.describe RigidWorkflow::WorkflowsHelper, type: :helper do
  include RigidWorkflow::WorkflowsHelper
  include ActionView::Helpers::TagHelper
  include ActionView::Helpers::DateHelper
  include ActionView::Context

  # Mocks
  def local_time(*)
  end

  describe "#format_datetime" do
    it "returns dash for blank value" do
      expect(format_datetime(nil)).to include("—")
      expect(format_datetime("")).to include("—")
    end
    it "returns local_time value" do
      allow(self).to receive(:local_time).and_return "1999-09-01"
      result = format_datetime(Time.current)
      expect(result).to include("1999")
    end
  end

  describe "#format_classname" do
    it "returns dash for blank value" do
      expect(format_classname(nil)).to include("—")
      expect(format_classname("")).to include("—")
    end

    it "returns code tag for valid value" do
      expect(format_classname("TestWorkflow")).to include("<code")
      expect(format_attribute("workflow_class", "TestWorkflow")).to include("TestWorkflow")
    end
  end

  describe "#format_duration" do
    it "returns dash for blank value" do
      expect(format_duration(nil)).to include("—")
      expect(format_duration("")).to include("—")
    end

    it "formats number with precision" do
      expect(format_duration(123.456)).to include("2m3s")
    end
  end

  describe "#format_identifier" do
    it "returns dash for blank value" do
      expect(format_identifier(nil)).to include("—")
      expect(format_identifier("")).to include("—")
    end

    it "returns code tag for valid value" do
      expect(format_identifier("abc123")).to include("<code")
      expect(format_attribute("id", "abc123")).to include("<code")
    end
  end

  describe "#format_json" do
    it "returns dash for blank value" do
      expect(format_json(nil)).to include("—")
      expect(format_json("")).to include("—")
    end

    it "returns pretty printed JSON" do
      json = { foo: "bar" }
      result = format_json(json)
      expect(result).to include("foo")
      expect(result).to include("bar")
    end
  end

  describe "#format_status" do
    it "returns gray badge for running status" do
      result = format_status("running")
      expect(result).to include("bg-gray-100")
      expect(result).to include("Running")
    end

    it "returns green badge for completed status" do
      result = format_status("completed")
      expect(result).to include("bg-green-100")
    end

    it "returns red badge for failed status" do
      result = format_status("failed")
      expect(result).to include("bg-red-100")
      expect(result).to include("Failed")
    end

    it "returns yellow badge for pending status" do
      result = format_status("pending")
      expect(result).to include("bg-yellow-100")
      expect(result).to include("Pending")
    end

    it "returns gray badge for unknown status" do
      result = format_status("unknown_status")
      expect(result).to include("bg-gray-100")
    end
  end

  describe "#format_default" do
    it "returns value as string" do
      expect(format_default("test")).to eq("test")
      expect(format_attribute("just_another_attr", "test")).to eq("test")
    end

    it "returns dash for blank values" do
      expect(format_default(nil)).to include("—")
      expect(format_default("")).to include("—")
    end
  end

  describe "#format_attribute" do
    it "dispatches to format_datetime for datetime keys" do
      allow(self).to receive(:format_datetime).and_return("formatted")
      expect(format_attribute("created_at", Time.current)).to eq("formatted")
    end

    it "dispatches to format_classname for classname keys" do
      allow(self).to receive(:format_classname).and_return("formatted_classname")
      expect(format_attribute("workflow_class", "TestWorkflow")).to eq("formatted_classname")
    end

    it "dispatches to format_json for json keys" do
      allow(self).to receive(:format_json).and_return('{"a":1}')
      expect(format_attribute("params", {})).to eq('{"a":1}')
    end

    it "dispatches to format_status for status key" do
      allow(self).to receive(:format_status).and_return("<span>running</span>")
      expect(format_attribute("status", "running")).to include("running")
    end
  end

  describe "#run_actions_for" do
    it 'returns "cancel" for pending status' do
      expect(run_actions_for("pending")).to eq("cancel")
    end

    it 'returns "cancel" for running status' do
      expect(run_actions_for("running")).to eq("retry, cancel")
    end

    it "returns empty string for completed status" do
      expect(run_actions_for("completed")).to eq("")
    end

    it 'returns "cancel" for compensating status' do
      expect(run_actions_for("compensating")).to eq("cancel")
    end

    it "returns empty string for completed status" do
      expect(run_actions_for("completed")).to eq("")
    end

    it "returns retry for failed status" do
      expect(run_actions_for("failed")).to eq("retry")
    end
  end
end
