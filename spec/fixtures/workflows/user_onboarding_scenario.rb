# frozen_string_literal: true
class UserOnboardingScenario < RigidWorkflow::Workflow
  class SendEmailActivity < RigidWorkflow::Activity
    def perform(template:, **)
      { sent: true, template: template }
    end
  end

  class CreateSandboxActivity < RigidWorkflow::Activity
    def perform(tier:, **)
      { sandbox_id: "sb-#{SecureRandom.hex(4)}", tier: tier }
    end
  end

  class DestroySandboxActivity < RigidWorkflow::Activity
    def perform(sandbox_id:, **)
      { destroyed: true, sandbox_id: sandbox_id }
    end
  end

  class NotifyExpiryActivity < RigidWorkflow::Activity
    def perform(**)
      { notified: true }
    end
  end

  def run
    tier = @params[:tier] || "free"
    user_id = @params[:user_id] || "test-user"

    step :send_welcome_email, SendEmailActivity, input: { template: "welcome" }

    if tier == "trial"
      sandbox_result =
        step :provision_sandbox,
             CreateSandboxActivity,
             input: {
               tier: "sandbox"
             }

      wait :trial_check, timeout: 14.days

      step :check_trial_status,
           NotifyExpiryActivity,
           input: {
             user_id: user_id
           }

      step :teardown_sandbox,
           DestroySandboxActivity,
           input: {
             sandbox_id: sandbox_result[:sandbox_id]
           }
    end

    step :send_onboarding_complete,
         SendEmailActivity,
         input: {
           template: "onboarding_complete"
         }
  end
end
