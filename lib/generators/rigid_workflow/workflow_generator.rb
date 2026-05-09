# frozen_string_literal: true

module RigidWorkflow
  module Generators
    # Generates a new workflow class file.
    class WorkflowGenerator < ::Rails::Generators::NamedBase
      source_root File.expand_path("templates", __dir__)

      def create_workflow_file
        template "workflow.rb.erb",
                 File.join("app/workflows", "#{file_name}.rb")
      end
    end
  end
end
