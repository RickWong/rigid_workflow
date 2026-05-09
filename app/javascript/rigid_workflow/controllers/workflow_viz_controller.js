import { Controller } from "@hotwired/stimulus";

// vis-timeline standalone build loads into window.vis
const { DataSet, Timeline } = window.vis;

function formatDuration(duration) {
  if (duration > 3600 * 1000) {
    return `${(duration / (3600 * 1000)).toFixed(0)}h`;
  } else if (duration > 60 * 1000) {
    return `${(duration / (60 * 1000)).toFixed(0)}m`;
  } else if (duration >= 1000) {
    return `${(duration / 1000).toFixed(0)}s`;
  } else {
    return `${duration}ms`;
  }
}

export default class extends Controller {
  static targets = ["chart", "listItemTemplate"];
  static values = { runId: String };

  async connect() {
    try {
      const response = await fetch(`/admin/rigid_workflow/runs/${this.runIdValue}.json`);
      const data = await response.json();
      this.workflowData = data;
      this.render(data);
    } catch (error) {
      console.error("Failed to load workflow run:", error);
    }
  }

  backgroundForStatus(status) {
    switch (status) {
      case "completed":
        return "!bg-green-100 !border-green-300";
      case "pending":
        return "!bg-yellow-100 !border-yellow-300";
      case "failed":
        return "!bg-red-100 !border-red-300";
      default:
        return "!bg-gray-100 !border-gray-300";
    }
  }

  render(data) {
    this.workflowData = data;
    this.steps = data.steps;
    this.signals = data.signals;

    const items = new DataSet();
    const startDate = new Date(data.workflow.started_at);
    const runEndDate = data.workflow.finished_at
      ? new Date(data.workflow.finished_at)
      : new Date(data.workflow.updated_at);

    const duration = runEndDate - startDate;
    const duration_suffix = formatDuration(duration);

    // Workflow overall
    items.add({
      id: data.workflow.id,
      content: `<div class="flex items-center justify-between gap-2"><span>${data.workflow.workflow_class} <i>${duration_suffix}</i></span></div>`,
      start: startDate,
      end: runEndDate,
      type: "range",
      selectable: false,
      className: `timeline-status-${data.workflow.status} ${this.backgroundForStatus(data.workflow.status)} !rounded !shadow-sm !font-medium !text-sm !text-gray-900`,
      order: data.workflow.id,
    });

    // Steps - render individual attempts
    data.steps.forEach((step) => {
      if (step.attempts && step.attempts.length > 0) {
        step.attempts.forEach((attempt) => {
          const startDate = new Date(attempt.started_at || step.started_at || step.created_at);
          const endDate = new Date(
            attempt.finished_at || attempt.failed_at || step.finished_at || +runEndDate,
          );

          const attempt_suffix = step.attempts.length > 1 ? ` (#${attempt.attempt_number})` : "";
          const duration = endDate - startDate;
          const duration_suffix = formatDuration(duration);

          items.add({
            id: attempt.id,
            content: `<div class="flex items-center justify-between gap-2"><span>${step.step_name}${attempt_suffix}</span><span class="text-xs text-gray-500 ml-2"> <i>${duration_suffix}</i></span></div>`,
            start: startDate,
            end: endDate,
            type: "range",
            className: `timeline-status-${attempt.status} cursor-pointer ${this.backgroundForStatus(attempt.status)} !rounded !shadow-sm !font-medium !text-sm !text-gray-900`,
            order: step.id + attempt.attempt_number * 0.001,
          });
        });
      } else {
        // Fallback: render step if no attempts
        const startDate = new Date(step.started_at || step.created_at);
        const endDate = new Date(step.finished_at || +runEndDate);

        const duration = endDate - startDate;
        const duration_suffix = formatDuration(duration);

        items.add({
          id: step.id,
          content: `<div class="flex items-center justify-between gap-2"><span>${step.step_name} <i>${duration_suffix}</i></span></div>`,
          start: startDate,
          end: endDate,
          type: "range",
          className: `timeline-status-${step.status} cursor-pointer !bg-blue-100 !border-blue-300 !rounded !shadow-sm !font-medium !text-sm !text-gray-900`,
          order: step.id,
        });
      }
    });

    // Signals
    data.signals.forEach((signal, index) => {
      const startDate = new Date(signal.created_at);
      const endDate = new Date(
        signal.received_at || signal.expires_at || signal.canceled_at || +runEndDate,
      );
      const isTimer = !!signal.expires_at;

      // Determine status for signal/timer
      let signalStatus = "pending";
      if (signal.canceled_at) {
        signalStatus = "canceled";
      } else if (signal.received_at) {
        signalStatus = "completed";
      }

      items.add({
        id: signal.id,
        content: `<div class="flex items-center justify-between gap-2"><span>${signal.name}</span></div>`,
        start: startDate,
        end: endDate,
        type: "range",
        className: `timeline-status-${signalStatus} cursor-pointer ${signal.canceled_at ? "!bg-gray-100 !border-gray-300" : isTimer ? "!bg-yellow-100 !border-yellow-300" : "!bg-purple-100 !border-purple-300"} !rounded !shadow-sm !font-medium !text-sm !text-gray-900`,
        order: signal.id,
      });
    });

    const options = {
      orientation: "top",
      stack: true,
      showCurrentTime: false,
      min: startDate - 0.1 * duration,
      max: runEndDate - 0.2 * -duration,
      zoomMax: duration * 1.3,
      zoomMin: 500,
      zoomKey: "shiftKey",
      horizontalScroll: true,
      verticalScroll: true,
      minHeight: 250,
      order: (a, b) => a.order - b.order,
    };

    this.chartTarget.innerHTML = "";
    const timeline = new Timeline(this.chartTarget, items, options);
  }
}
