# frozen_string_literal: true

module RigidWorkflow
  module Generators
    # Generates a new activity class file.
    class ActivityGenerator < ::Rails::Generators::NamedBase
      source_root File.expand_path("templates", __dir__)

      def create_activity_file
        template "activity.rb.erb",
                 File.join("app/workflows/activities", "#{file_name}.rb")
      end
    end
  end
end
