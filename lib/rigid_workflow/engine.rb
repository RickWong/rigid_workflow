# frozen_string_literal: true

module RigidWorkflow
  # Rails engine for RigidWorkflow.
  # Provides the plugin infrastructure for integrating with Rails applications.
  class Engine < ::Rails::Engine
    isolate_namespace RigidWorkflow

    # Zeitwerk handles autoloading and reloading of the app/ but not the lib/.
    initializer "rigid_workflow.zeitwerk" do
      Rails.autoloaders.main.push_dir(Engine.root.join("lib/rigid_workflow"), namespace: RigidWorkflow)
    end

    initializer "rigid_workflow.assets" do |app|
      app.config.assets.paths << root.join("app/assets/stylesheets")
      app.config.assets.paths << root.join("app/javascript")
    end

    initializer "rigid_workflow.importmap", before: "importmap" do |app|
      if app.config.respond_to?(:importmap)
        app.config.importmap.paths << root.join("config/importmap.rb")

        if Rails.env.development?
          app.config.importmap.cache_sweepers << Engine.root.join(
            "app/javascript"
          )
        end
      end
    end

    initializer "rigid_workflow.assets.precompile" do |app|
      app.config.assets.precompile += %w[rigid_workflow/application.css]
    end
  end
end
