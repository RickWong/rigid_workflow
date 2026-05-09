# frozen_string_literal: true

require "uuid7"

module RigidWorkflow
  # Generates and validates UUIDv7 identifiers.
  # UUIDv7 provides time-ordered IDs for efficient database indexing.
  class IdGenerator
    def self.uuid_v7
      UUID7.generate
    end

    def self.valid_uuid?(value)
      return false if value.nil? || value.to_s.empty?

      value.to_s.match?(
        /\A[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i
      )
    end
  end
end
