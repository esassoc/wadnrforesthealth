import { AsyncPipe } from "@angular/common";
import { Component, ChangeDetectionStrategy } from "@angular/core";
import { RouterModule } from "@angular/router";
import { Observable } from "rxjs";

import { PageHeaderComponent } from "src/app/shared/components/page-header/page-header.component";
import { TruncateWordsPipe } from "src/app/shared/pipes/truncate-words.pipe";
import { ClassificationService } from "src/app/shared/generated/api/classification.service";
import { FirmaPageTypeEnum } from "src/app/shared/generated/enum/firma-page-type-enum";
import { ClassificationWithProjectCount } from "src/app/shared/generated/model/classification-with-project-count";

@Component({
    selector: "classifications",
    standalone: true,
    imports: [PageHeaderComponent, RouterModule, AsyncPipe, TruncateWordsPipe],
    templateUrl: "./classifications.component.html",
    changeDetection: ChangeDetectionStrategy.Eager,
    styleUrls: ["./classifications.component.scss"],
})
export class ClassificationsComponent {
    public classifications$: Observable<ClassificationWithProjectCount[]>;

    public customRichTextTypeID: number = FirmaPageTypeEnum.Classifications;

    constructor(
        private classificationService: ClassificationService,
    ) {}

    ngOnInit(): void {
        this.classifications$ = this.classificationService.listWithProjectCountClassification();
    }

    public tileColor(classification: ClassificationWithProjectCount): string {
        return classification?.ThemeColor || "var(--card-body-bg-color)";
    }

}
