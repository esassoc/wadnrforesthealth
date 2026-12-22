import { Component, Input, ChangeDetectionStrategy } from "@angular/core";

import { IconComponent } from "../../icon/icon.component";
import { RouterLink, RouterLinkActive } from "@angular/router";

@Component({
    selector: "workflow-nav-item",
    imports: [IconComponent, RouterLink, RouterLinkActive],
    templateUrl: "./workflow-nav-item.component.html",
    changeDetection: ChangeDetectionStrategy.Eager,
    styleUrls: ["./workflow-nav-item.component.scss"]
})
export class WorkflowNavItemComponent {
    @Input() navRouterLink: string | string[];
    @Input() complete: boolean = false;
    @Input() disabled: boolean = false;
    @Input() required: boolean = true;
    @Input() hasChanges: boolean = false;

    constructor() {}
}
