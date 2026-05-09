import "@hotwired/turbo-rails";
import LocalTime from "local-time";
import "rigid_workflow/controllers";

LocalTime.start();

document.addEventListener("turbo:morph", () => {
  LocalTime.run();
});
