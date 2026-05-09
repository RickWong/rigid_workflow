# frozen_string_literal: true

module TestWorkflows
  class TestActivity < RigidWorkflow::Activity
    def perform(message: "Hello", **)
      { message: message, performed: true }
    end
  end

  class SlowActivity < RigidWorkflow::Activity
    def perform(seconds: 0.01, **)
      sleep(seconds)
      { status: "done", duration: seconds }
    end
  end

  class FailingActivity < RigidWorkflow::Activity
    def perform(**)
      raise "Expected failure"
    end
  end
end

class TestWorkflow < RigidWorkflow::Workflow
  class SimpleActivity < RigidWorkflow::Activity
    def perform(message: "test", **)
      { message: message }
    end
  end

  def run
    step :simple, TestWorkflows::TestActivity, input: { message: "Hello" }
  end
end

class SignalWorkflow < RigidWorkflow::Workflow
  def run
    step :first, TestWorkflows::TestActivity
    wait :continue
    step :second, TestWorkflows::TestActivity
  end
end
