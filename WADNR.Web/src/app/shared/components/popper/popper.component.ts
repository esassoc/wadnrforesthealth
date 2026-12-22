import { Component, Input, OnInit, TemplateRef, ChangeDetectionStrategy } from "@angular/core";
import { NgTemplateOutlet } from "@angular/common";

@Component({
    selector: "popper",
    templateUrl: "./popper.component.html",
    styleUrls: ["./popper.component.scss"],
    changeDetection: ChangeDetectionStrategy.Eager,
    imports: [NgTemplateOutlet]
})
export class PopperComponent implements OnInit {
    @Input() context: TemplateRef<any>;
    @Input() title: TemplateRef<any> | string;
    constructor() {}

    ngOnInit(): void {}

    get titleAsTemplate(): TemplateRef<any> | null {
        return this.title instanceof TemplateRef ? this.title : null;
    }

    get titleAsString(): string | null {
        return typeof this.title === "string" ? this.title : null;
    }
}
