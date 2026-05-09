# frozen_string_literal: true
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "local-time", to: "local-time.es2017-esm.js"

pin "rigid_workflow/application", to: "rigid_workflow/application.js"
pin_all_from RigidWorkflow::Engine.root.join(
               "app/javascript/rigid_workflow/controllers"
             ),
             under: "rigid_workflow/controllers"
