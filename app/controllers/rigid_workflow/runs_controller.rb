# frozen_string_literal: true
module RigidWorkflow
  # Manages workflow run CRUD operations and bulk actions.
  # Provides views for listing, filtering, and controlling workflow runs.
  class RunsController < ApplicationController
    helper WorkflowsHelper

    def index
      @runs = filter_runs.page(page_params)
    end

    def pending_runs
      @runs = filter_runs(%i[pending]).page(page_params)
      render :index
    end

    def active_runs
      @runs = filter_runs(%i[running]).page(page_params)
      render :index
    end

    def completed_runs
      @runs = filter_runs(%i[completed]).page(page_params)
      render :index
    end

    def failed_runs
      @runs = filter_runs(%i[failed]).page(page_params)
      render :index
    end

    def show
      @run =
        RigidWorkflow::Run.includes(steps: :attempts, signals: []).find(
          params[:id]
        )
      respond_to do |format|
        format.html
        format.json do
          render json: {
                   workflow: @run,
                   steps:
                     @run
                       .steps
                       .includes(:attempts)
                       .order(:id)
                       .map { |s|
                         s.attributes.merge(
                           attempts:
                             s.attempts.order(:attempt_number).map(&:attributes)
                         )
                       },
                   signals: @run.signals.order(:id)
                 }
        end
      end
    end

    ALLOWED_BULK_ACTIONS = %i[retry cancel].freeze

    def bulk_action
      permitted = bulk_action_params
      return render_error("Invalid action") unless permitted[:action]

      runs = RigidWorkflow::Run.where(id: permitted[:ids])
      success_count = 0
      errors = []

      runs.each do |run|
        begin
          case permitted[:action]
          when :retry
            run.retry!
          when :cancel
            run.cancel!
          end
          success_count += 1
        rescue => error
          errors << "#{run.id}: #{error.message}"
        end
      end

      action_label =
        permitted[:action] == :retry ? "retry" : permitted[:action].to_s
      notice =
        "Applied #{action_label} to #{success_count} #{"run".pluralize(success_count)}."
      notice +=
        " #{errors.join(', ')} #{"run".pluralize(errors.size)} failed." if errors.any?

      # Redirect to show page if single run, otherwise to referrer or list
      if permitted[:ids].size == 1
        redirect_to runs_show_path(permitted[:ids].first), notice: notice
      else
        redirect_to request.referrer || admin_rigid_workflow_runs_path,
                    notice: notice
      end
    end

    private

    def bulk_action_params
      permitted = params.permit(:authenticity_token, :bulk_action, ids: [])
      {
        ids: Array(permitted[:ids]).select(&:present?),
        action:
          (
            if ALLOWED_BULK_ACTIONS.include?(permitted[:bulk_action]&.to_sym)
              permitted[:bulk_action].to_sym
            else
              nil
            end
          )
      }
    end

    def render_error(message)
      redirect_to request.referrer || admin_rigid_workflow_runs_path,
                  alert: message
    end

    def page_params
      page = params[:page].to_i
      page.positive? ? page : 1
    end

    def filter_runs(statuses = nil, workflow_class: nil)
      RigidWorkflow::Run.filter_runs(
        statuses,
        workflow_class: workflow_class || params[:workflow]
      )
    end
  end
end
