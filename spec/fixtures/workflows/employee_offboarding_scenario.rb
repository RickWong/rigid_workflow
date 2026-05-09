# frozen_string_literal: true
class EmployeeOffboardingScenario < RigidWorkflow::Workflow
  class ScheduleExitInterviewActivity < RigidWorkflow::Activity
    def perform(employee_id:, **)
      { meeting_scheduled: true, employee_id: employee_id }
    end
  end

  class DisableAccountsActivity < RigidWorkflow::Activity
    def perform(employee_id:, services:, **)
      { disabled: services, employee_id: employee_id }
    end
  end

  class TransferOwnershipActivity < RigidWorkflow::Activity
    def perform(employee_id:, target_id:, type:, **)
      { transferred: true, type: type, from: employee_id, to: target_id }
    end
  end

  class RevokeAccessActivity < RigidWorkflow::Activity
    def perform(employee_id:, **)
      { revoked: true, employee_id: employee_id }
    end
  end

  class ProcessFinalPaycheckActivity < RigidWorkflow::Activity
    def perform(employee_id:, pto_days: 0, **)
      { processed: true, amount: pto_days * 200 }
    end
  end

  class ArchiveAccountActivity < RigidWorkflow::Activity
    def perform(employee_id:, **)
      { archived: true, employee_id: employee_id }
    end
  end

  def run
    employee_id = @params[:employee_id] || "emp-default"
    manager_id = @params[:manager_id] || "mgr-default"
    pto_days = @params[:pto_days] || 5

    step :schedule_exit_interview,
         ScheduleExitInterviewActivity,
         input: {
           employee_id: employee_id
         }

    step :disable_accounts,
         DisableAccountsActivity,
         input: {
           employee_id: employee_id,
           services: %w[google github aws vpn]
         }

    step :transfer_documents,
         TransferOwnershipActivity,
         input: {
           employee_id: employee_id,
           target_id: manager_id,
           type: "documents"
         }

    step :transfer_projects,
         TransferOwnershipActivity,
         input: {
           employee_id: employee_id,
           target_id: manager_id,
           type: "projects"
         }

    step :revoke_access,
         RevokeAccessActivity,
         input: {
           employee_id: employee_id
         }

    step :process_final_paycheck,
         ProcessFinalPaycheckActivity,
         input: {
           employee_id: employee_id,
           pto_days: pto_days
         }

    step :archive_account,
         ArchiveAccountActivity,
         input: {
           employee_id: employee_id
         }
  end
end
