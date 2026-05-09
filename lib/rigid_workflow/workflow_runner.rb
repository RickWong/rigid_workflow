# frozen_string_literal: true

module RigidWorkflow
  # Executes workflow definitions.
  # Handles step execution, signal waiting, loops, parallel and race blocks.
  class WorkflowRunner
    def initialize(workflow_run)
      @workflow_run = workflow_run
      @params = workflow_run.params.with_indifferent_access
      @activity_cache = workflow_run.steps.reload.index_by(&:step_name)
      @signal_cache = workflow_run.signals.reload.index_by(&:name)
      @activity_names_seen = Set.new
      @parallel_mode = false
      @race_mode = false
      @loop_stack = []
      @loop_index_stack = []
      @suspensions = []
      @parallel_results = nil
      @race_winner = nil
    end

    def run(&block)
      instance_eval(&block)
    end

    def step(name, activity_class, **options)
      full_name = build_step_name(name)
      if @activity_names_seen.include?(full_name)
        raise DuplicateNameError.new(
                "Activity '#{full_name}' cannot be called more than once"
              )
      end

      @activity_names_seen << full_name
      step = @activity_cache[full_name]

      if step&.completed?
        result = StepResult.new(step.status, step.current_attempt&.output)
        handle_completed(name, result)
        return result
      end

      if step&.failed?
        unless step.attempt_count < step.max_attempts
          raise ActivityFailedError.new(step)
        end

        schedule_retry(step)
        handle_suspension
      end

      if step&.pending?
        schedule_step(step.id, options)
        handle_suspension
      end

      force_async =
        activity_class.respond_to?(:force_async?) && activity_class.force_async?
      should_async =
        force_async || options[:async] || options[:wait] || options[:wait_until]

      if !@parallel_mode && !@race_mode && !should_async && step.nil?
        step = create_workflow_step(full_name, activity_class, options)

        step.start!
        activity = activity_class.new(step)
        input_hash = step.input.deep_symbolize_keys

        begin
          result = activity.perform(**input_hash)
          step.complete!(result)
        rescue StandardError => error
          handle_activity_error(step, error)
        end

        @activity_cache[full_name] = step
        handle_completed(
          name,
          StepResult.new(step.status, step.current_attempt&.output)
        )
        return StepResult.new(step.status, step.current_attempt&.output)
      end

      if step.nil?
        step = create_workflow_step(full_name, activity_class, options)
        schedule_step(step.id, options)

        if should_async && !@parallel_mode && !@race_mode
          @suspensions << :suspend
          throw :suspend
        end
      end

      handle_suspension
    end

    def memo(name)
      full_name = "memo_#{name}"
      @memory ||= (@workflow_run.memory || {}).to_h.with_indifferent_access

      return @memory[full_name] if @memory.key?(full_name)

      value = yield
      @memory[full_name] = value
      @workflow_run.memory = @memory
      value
    end

    def loop(name, collection, &block)
      @memory ||= (@workflow_run.memory || {}).to_h.with_indifferent_access

      full_name = name.to_s
      full_name = "#{@loop_stack.last}_" + full_name if @loop_stack.any?

      memory_key = "loop_#{full_name}"
      index = @memory[memory_key] || 0
      return if index >= collection.size

      @loop_stack.push(name)
      @loop_index_stack.push(index)

      @workflow_run.memory = @memory
      collection.each_with_index do |item, current_index|
        next if current_index < index

        @memory[memory_key] = current_index
        @loop_index_stack[-1] = current_index
        yield(item, current_index)
      end

      @memory.delete(memory_key)
    ensure
      @loop_stack.pop
      @loop_index_stack.pop
    end

    def wait(name, timeout: nil, **options)
      full_name = name.to_s
      full_name =
        "#{@loop_stack.last}_#{@loop_index_stack.last}_" +
          full_name if @loop_stack.any?

      signal = @signal_cache[full_name]

      if signal&.received?
        @signal_cache[full_name] = signal
        result = signal.payload
        handle_completed(name, result)
        return result
      end

      if signal&.expired?
        signal.update!(received_at: Time.current) unless signal.received?
        @signal_cache[full_name] = signal
        handle_completed(name, nil)
        return nil
      end

      if signal.nil?
        is_timer =
          timeout.is_a?(ActiveSupport::Duration) || timeout.is_a?(Numeric)

        if is_timer
          signal =
            @workflow_run.signals.create!(
              name: full_name,
              expires_at: Time.current + timeout,
              payload: options[:payload] || {}
            )
          schedule_timer(signal.id, wait: timeout)
        else
          signal = @workflow_run.signals.create!(name: full_name)
        end
      end

      @signal_cache[full_name] = signal

      return handle_suspension if @race_mode

      throw :suspend unless @parallel_mode
      handle_suspension
      nil
    end

    def parallel(name)
      if @parallel_mode || @race_mode
        raise NestedBlockError,
              "Nesting parallel or race blocks is not supported"
      end

      @parallel_results = {}
      old_mode = @parallel_mode
      @parallel_mode = true
      yield
      @parallel_mode = old_mode

      if @suspensions.any?
        throw :suspend
      else
        @parallel_results.dup.tap { @parallel_results = nil }
      end
    ensure
      @parallel_mode = old_mode
    end

    def race(name)
      if @parallel_mode || @race_mode
        raise NestedBlockError,
              "Nesting parallel or race blocks is not supported"
      end

      @race_winner = nil
      old_mode = @race_mode
      @race_mode = true
      yield
      @race_mode = old_mode

      if @race_winner
        @race_winner.dup.tap { @race_winner = nil }
      elsif @suspensions.any?
        throw :suspend
      end
    ensure
      @race_mode = old_mode
    end

    private

    def create_workflow_step(full_name, activity_class, options)
      @workflow_run.steps.create!(
        step_name: full_name,
        activity_class: activity_class.to_s,
        status: :enqueued,
        input: options[:input] || @params,
        max_attempts:
          options[:max_attempts] || RigidWorkflow.config.max_attempts
      )
    end

    def handle_activity_error(step, error)
      error_details = {
        error: error.class.to_s,
        message: error.message,
        backtrace: error.backtrace&.first(5)
      }

      # Mark current attempt as failed (Bug 1 fix)
      step.current_attempt&.update!(
        status: :failed,
        failed_at: Time.current,
        error_details: error_details
      )

      if step.attempt_count >= step.max_attempts
        step.update!(status: :failed)
        raise ActivityFailedError.new(step)
      else
        schedule_retry(step, error_details)

        @suspensions << :suspend
        throw :suspend
      end
    end

    def build_step_name(name)
      full_name = name.to_s
      if @loop_stack.any?
        @loop_stack.reverse_each.with_index do |n, i|
          full_name = "#{n}_#{@loop_index_stack[i]}_" + full_name
        end
      end
      full_name
    end

    def schedule_step(step_id, options = {})
      RigidWorkflow::ActivityJob.set(
        wait: options[:wait],
        wait_until: options[:wait_until],
        priority: options[:priority] || @workflow_run.created_at.to_i
      ).perform_later(step_id)
    end

    def schedule_timer(signal_id, options = {})
      RigidWorkflow::TimerJob.set(
        wait: options[:wait],
        wait_until: options[:wait_until],
        priority: options[:priority]
      ).perform_later(signal_id)
    end

    def handle_completed(name, result)
      if @parallel_mode
        @parallel_results[name] = result
      elsif @race_mode && @race_winner.nil?
        @race_winner = { name: name, result: result }
      end
    end

    def handle_suspension
      @suspensions << :suspend
      throw :suspend unless @parallel_mode || @race_mode
    end

    def schedule_retry(step, error_details = nil, retry_options = {})
      retry_delay =
        retry_options[:retry_delay] || RigidWorkflow.config.retry_delay
      max_exponent = 10
      exponent = [step.attempt_count, max_exponent].min
      base_delay = retry_delay * (2**exponent)

      # ±20% jitter
      jitter = base_delay * 0.2 * (rand * 2 - 1)
      delay = [base_delay + jitter, 1.second].max

      step.attempts.create!(
        attempt_number: step.attempt_count + 1,
        status: :pending,
        input: step.input
      )

      step.update!(status: :enqueued, scheduled_at: Time.current + delay)

      RigidWorkflow.instrument(
        "step.retry",
        run_id: step.rigid_workflow_run_id,
        step_id: step.id,
        attempt: step.attempt_count,
        delay: delay
      )

      schedule_step(step.id, wait: delay)
    end
  end
end
