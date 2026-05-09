# frozen_string_literal: true

require "rails/generators"
require "rails/generators/migration"

module RigidWorkflow
  module Generators
    # Installs RigidWorkflow into a Rails application.
    # Generates initializer, routes, and optional migrations.
    class InstallGenerator < ::Rails::Generators::Base
      include Rails::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      class_option :with_migrations,
                   type: :boolean,
                   default: true,
                   desc: "Generate migrations"

      # Standard Rails migration timestamp format
      def self.next_migration_number(dirname)
        next_num = Time.now.utc.strftime("%Y%m%d%H%M%S").to_i
        current_num = current_migration_number(dirname)
        next_num <= current_num ? (current_num + 1).to_s : next_num.to_s
      end

      def install
        template "initializer.rb.erb", "config/initializers/rigid_workflow.rb"
        route "mount RigidWorkflow::Engine => '/admin/rigid_workflow'"

        if options[:with_migrations]
          migration_template(
            "migration.rb.erb",
            "db/migrate/create_rigid_workflow_tables.rb"
          )
        end

        display_success_message
      end

      private

      # Accessible inside your migration.rb.erb as <%= migration_version %>
      def migration_version
        "[#{ActiveRecord::VERSION::MAJOR}.#{ActiveRecord::VERSION::MINOR}]"
      end

      def display_success_message
        say "\nRigidWorkflow installed successfully!", :green
        say "\nNext steps:"
        say "  1. Run: rails db:migrate"
        say "  2. Define your workflow in app/workflows/"
        say "  3. Start workflow: MyWorkflow(param: 1)"
        say ""
      end
    end
  end
end
