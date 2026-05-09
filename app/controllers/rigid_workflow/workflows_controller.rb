# frozen_string_literal: true

module RigidWorkflow
  # Provides workflow statistics and failed workflow reporting.
  # Shows workflow performance metrics and error details.
  class WorkflowsController < ApplicationController
    def index
      @stats = self.class.stats_for_ever
    end
  end
end
