# frozen_string_literal: true

# Namespace for RigidWorkflow controllers.
module RigidWorkflow
  parent_class =
    begin
      RigidWorkflow.config.admin_controller.constantize
    rescue NameError
      raise ArgumentError,
            "Please set config.admin_controller in RigidWorkflow initializer."
    end

  # Base controller for RigidWorkflow admin interface.
  # Inherits from the configured admin controller and provides shared functionality.
  class ApplicationController < parent_class
    include Rails.application.routes.url_helpers
    include LocalTimeHelper

    protect_from_forgery with: :exception

    layout "rigid_workflow/layouts/application"

    def default_url_options
      {
        host: ENV.fetch("HOST", "localhost"),
        protocol: ENV.fetch("PROTOCOL", "http")
      }
    end

    private

    before_action :set_admin_sidebar

    def set_admin_sidebar
      @sidebar = [
        {
          heading: "Rigid Workflow",
          items: [
            { name: "Overview", path: overview_path },
            {
              name: "Completed runs",
              count: RigidWorkflow::Run.where(status: %i[completed]).count,
              path: completed_runs_path
            },
            {
              name: "Active runs",
              count: RigidWorkflow::Run.where(status: %i[running]).count,
              path: active_runs_path
            },
            {
              name: "Pending runs",
              count: RigidWorkflow::Run.where(status: %i[pending]).count,
              path: pending_runs_path
            },
            {
              name: "Failed runs",
              count: RigidWorkflow::Run.where(status: %i[failed]).count,
              path: failed_runs_path
            }
          ]
        }
      ]
    end

    def self.stats_for_ever
      ActiveRecord::Base.connection.execute(<<-SQL)
        SELECT
          r.workflow_class,
          COUNT(DISTINCT CASE WHEN r.status = 'completed' THEN r.id END) as completed_runs,
          COUNT(DISTINCT CASE WHEN r.status = 'running' THEN r.id END) as active_runs,
          COUNT(DISTINCT CASE WHEN r.status = 'pending' THEN r.id END) as pending_runs,
          COUNT(DISTINCT CASE WHEN r.status = 'failed' THEN r.id END) as failed_runs,
          100.0 * COUNT(DISTINCT CASE WHEN r.status = 'completed' THEN r.id END) /
            NULLIF(COUNT(DISTINCT CASE WHEN r.status IN ('completed', 'failed') THEN r.id END), 0) as success_rate,
          PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY (r.finished_at - r.started_at)) as p50_duration
        FROM rigid_workflow_runs r
        GROUP BY r.workflow_class
      SQL
    end

    def self.unique_workflows_in_ever
      ActiveRecord::Base.connection.execute(<<-SQL)
        SELECT
          DISTINCT(r.workflow_class)
        FROM rigid_workflow_runs r
        GROUP BY r.workflow_class
      SQL
    end
  end
end
