import { Component, Input, ChangeDetectionStrategy } from "@angular/core";
import { CustomRichTextComponent } from "src/app/shared/components/custom-rich-text/custom-rich-text.component";

@Component({
    changeDetection: ChangeDetectionStrategy.Eager,
    selector: "workflow-help",
    imports: [CustomRichTextComponent],
    templateUrl: "./workflow-help.component.html",
    styleUrls: ["./workflow-help.component.scss"]
})
export class WorkflowHelpComponent {
    @Input() customRichTextTypeID: number;
}
