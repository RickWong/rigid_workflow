import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading";
import { application } from "rigid_workflow/controllers/application";

eagerLoadControllersFrom("rigid_workflow/controllers", application);
