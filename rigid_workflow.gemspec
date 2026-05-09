Gem::Specification.new do |spec|
  spec.name = "rigid_workflow"
  spec.version = "1.0.0"
  spec.authors = ["Rick Wong"]
  spec.email = ["slaloms-bonbon.4d@icloud.com"]
  spec.license = "AGPL-3.0-or-later"

  spec.summary = "A workflow orchestration engine for Rails"
  spec.description = <<~DESC
    Rigid Workflow is a durable workflow orchestration engine for Rails applications.
    It provides a DSL for defining durable workflows with support for:
    - Sequential and parallel execution
    - Controlled race conditions
    - Wait signals and timeouts
    - Retry logic with exponential backoff
    - Rescuing from errors and compensating
    - Persistent state and history
    - Admin UI to inspect and manage workflows
    - Built on Rails and ActiveJob
  DESC
  spec.homepage = "https://github.com/RickWong/rigid_workflow"
  spec.required_ruby_version = ">= 3.1"

  spec.files = Dir["{app,config,db,lib}/**/*", "LICENSE.txt", "README.md"]
  spec.bindir = "exe"
  spec.executables = []

  spec.add_dependency "rails", ">= 7.0"
  spec.add_dependency "local_time", ">= 3.0"
  spec.add_dependency "uuid7"
  spec.add_dependency "kaminari"

  spec.add_development_dependency "database_cleaner"
  spec.add_development_dependency "rspec-rails", "~> 6.0"
  spec.add_development_dependency "rubocop"
  spec.add_development_dependency "sqlite3"
end
