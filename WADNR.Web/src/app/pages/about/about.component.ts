import { Component, OnInit, ChangeDetectionStrategy } from "@angular/core";
import { CustomPageComponent } from "src/app/shared/components/custom-page/custom-page.component";

@Component({
    selector: "about",
    standalone: true,
    templateUrl: "./about.component.html",
    styleUrls: ["./about.component.scss"],
    changeDetection: ChangeDetectionStrategy.Eager,
    imports: [CustomPageComponent],
})
export class AboutComponent implements OnInit {
    constructor() {}

    ngOnInit(): void {}
}
