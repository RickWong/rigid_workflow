# frozen_string_literal: true

require "spec_helper"

RSpec.describe RigidWorkflow do
  describe ".on and .instrument" do
    it "triggers a subscriber when an event is instrumented" do
      received_payload = nil
      event_name = "test_event"

      # Subscribe to the event
      subscription =
        RigidWorkflow.on(event_name) { |payload| received_payload = payload }

      # Instrument the event
      RigidWorkflow.instrument(event_name, { foo: "bar" }) do
        # block logic
      end

      expect(received_payload).to eq({ foo: "bar" })

      # Cleanup
      ActiveSupport::Notifications.unsubscribe(subscription)
    end

    it "returns the result of the block passed to .instrument" do
      result = RigidWorkflow.instrument("test_event") { "return_value" }

      expect(result).to eq("return_value")
    end
  end
end
