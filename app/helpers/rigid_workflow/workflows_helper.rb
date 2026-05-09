# frozen_string_literal: true

module RigidWorkflow
  # Formats workflow attributes for display in views.
  # Handles identifiers, datetimes, durations, JSON, and status badges.
  module WorkflowsHelper
    IDENTIFIER_KEYS = %w[id workflow_run_id run_id].freeze
    DATETIME_KEYS = %w[created_at updated_at finished_at started_at].freeze
    CLASSNAME_KEYS = %w[
      job_class
      class_name
      activity_class
      workflow_class
    ].freeze
    DURATION_KEYS = %w[duration].freeze
    JSON_KEYS = %w[memory params].freeze
    STATUS_KEYS = %w[status].freeze

    def format_attribute(key, value)
      return format_identifier(value) if IDENTIFIER_KEYS.include?(key)
      return format_datetime(value) if DATETIME_KEYS.include?(key)
      return format_classname(value) if CLASSNAME_KEYS.include?(key)
      return format_duration(value) if DURATION_KEYS.include?(key)
      return format_json(value) if JSON_KEYS.include?(key)
      return format_status(value) if STATUS_KEYS.include?(key)
      format_default(value)
    end

    def format_identifier(value)
      return content_tag(:span, "—", class: "text-gray-400") if value.blank?
      content_tag(
        :code,
        value,
        class: "text-xs font-mono text-gray-500 select-all"
      )
    end

    def format_datetime(value)
      return content_tag(:span, "—", class: "text-gray-400") if value.blank?
      content_tag(
        :span,
        local_time(value, format: "%Y-%m-%d %H:%M:%S"),
        class: "text-sm"
      )
    end

    def format_classname(value)
      return content_tag(:span, "—", class: "text-gray-400") if value.blank?
      content_tag(
        :code,
        value,
        class: "text-sm font-mono font-medium text-gray-900 select-all"
      )
    end

    def format_duration(value)
      return content_tag(:span, "—", class: "text-gray-400") if value.blank?
      mins = value > 60 ? "#{(value / 60.0).floor}m" : ""
      secs = (value < 60 ? "%.2gs" : "%.0fs") % (value % 60)
      content_tag(:span, "#{mins}#{secs}", class: "text-sm")
    end

    def format_json(value)
      return content_tag(:span, "—", class: "text-gray-400") if value.blank?
      content_tag(
        :pre,
        JSON.pretty_generate(value),
        class: "text-xs max-h-30 overflow-y-auto"
      )
    end

    def format_status(value)
      badge_class =
        case value.to_s.downcase
        when "completed"
          "bg-green-100 text-green-800"
        when "failed", "error", "cancelled"
          "bg-red-100 text-red-800"
        when "pending"
          "bg-yellow-100 text-yellow-800"
        else
          "bg-gray-100 text-gray-800"
        end

      content_tag(
        :span,
        value.to_s.humanize,
        class:
          "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{badge_class}"
      )
    end

    def format_default(value)
      value.to_s.presence || content_tag(:span, "—", class: "text-gray-400")
    end

    def run_actions_for(status)
      case status.to_s
      when "pending", "compensating"
        "cancel"
      when "running"
        "retry, cancel"
      when "failed"
        "retry"
      else
        ""
      end
    end
  end
end
