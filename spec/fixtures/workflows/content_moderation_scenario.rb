# frozen_string_literal: true
class ContentModerationScenario < RigidWorkflow::Workflow
  class RunAIScanActivity < RigidWorkflow::Activity
    def perform(content:, **)
      confidence = content.to_s.include?("suspicious") ? 0.6 : 0.95
      { confidence: confidence, flagged: confidence < 0.9 }
    end
  end

  class AutoApproveActivity < RigidWorkflow::Activity
    def perform(**)
      { published: true }
    end
  end

  class AutoRejectActivity < RigidWorkflow::Activity
    def perform(reason:, **)
      { rejected: true, reason: reason }
    end
  end

  class NotifyAdminActivity < RigidWorkflow::Activity
    def perform(**)
      { notified: true }
    end
  end

  class PublishContentActivity < RigidWorkflow::Activity
    def perform(**)
      { published: true }
    end
  end

  def run
    content = @params[:content] || "sample content"

    scan_result = step :ai_scan, RunAIScanActivity, input: { content: content }

    if scan_result[:confidence] > 0.9
      step :auto_approve, AutoApproveActivity
      step :finish, PublishContentActivity
    elsif scan_result[:confidence] > 0.5
      step :notify_admin, NotifyAdminActivity

      race :decision_race do
        wait :approve_decision
        wait :reject_decision
      end

      step :process_decision, NotifyAdminActivity
      step :finish, PublishContentActivity
    else
      step :auto_reject,
           AutoRejectActivity,
           input: {
             reason: "Low confidence score"
           }
    end
  end
end
