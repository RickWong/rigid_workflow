import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = [
    "row",
    "actionBar",
    "selectAll",
    "actionForm",
    "action",
    "actionButton",
    "count",
  ];

  toggleAll() {
    const isChecked = this.selectAllTarget.checked;
    this.rowTargets.forEach((cb) => (cb.checked = isChecked));
    this.updateActionBar();
  }

  toggleRow() {
    const allChecked = this.rowTargets.every((cb) => cb.checked);
    const someChecked = this.rowTargets.some((cb) => cb.checked);

    this.selectAllTarget.checked = allChecked;
    this.selectAllTarget.indeterminate = someChecked && !allChecked;
    this.updateActionBar();
  }

  deselectAll() {
    this.rowTargets.forEach((cb) => (cb.checked = false));
    this.selectAllTarget.checked = false;
    this.selectAllTarget.indeterminate = false;
    this.updateActionBar();
  }

  updateActionBar() {
    const selectedRows = this.rowTargets.filter((cb) => cb.checked);
    const hasSelection = selectedRows.length > 0;

    if (hasSelection) {
      this.actionBarTarget.classList.remove("hidden");
    } else {
      this.actionBarTarget.classList.add("hidden");
    }

    this.actionButtonTargets.forEach((btn) => {
      const type = btn.dataset.type;
      let count = 0;
      selectedRows.forEach((cb) => {
        const actions = cb
          .closest("tr")
          .dataset.actions.split(",")
          .map((a) => a.trim());
        if (actions.includes(type)) count++;
      });

      btn.querySelector('[data-selection-target="count"]').textContent = count;
      btn.disabled = count === 0;
      btn.classList.toggle("opacity-50", count === 0);
      btn.classList.toggle("cursor-not-allowed", count === 0);
    });
  }

  submitBulk(event) {
    if (event.currentTarget.disabled) return;
    this.actionTarget.value = event.currentTarget.dataset.type;

    // Collect IDs from checked checkboxes
    const ids = new Set();
    this.rowTargets.forEach(cb => {
      if (cb.checked) ids.add(cb.value);
    });

    // Include IDs from existing hidden fields (for single-item views like show page)
    this.actionFormTarget.querySelectorAll('input[name="ids[]"]').forEach(el => {
      ids.add(el.value);
    });

    // Rebuild ids[] inputs
    this.actionFormTarget.querySelectorAll('input[name="ids[]"]').forEach(el => el.remove());
    ids.forEach(id => {
      const input = document.createElement('input');
      input.type = 'hidden';
      input.name = 'ids[]';
      input.value = id;
      this.actionFormTarget.appendChild(input);
    });

    this.actionFormTarget.submit();
  }
}
