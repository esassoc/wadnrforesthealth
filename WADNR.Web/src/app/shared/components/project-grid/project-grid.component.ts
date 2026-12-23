import { Component, Input, Output, EventEmitter, OnInit, signal, ChangeDetectionStrategy } from "@angular/core";
import { WADNRGridComponent } from "src/app/shared/components/wadnr-grid/wadnr-grid.component";
import { ColDef } from "ag-grid-community";
import { ProjectGridRow } from "src/app/shared/generated/model/project-grid-row";
import { finalize } from "rxjs";
import { ButtonLoadingDirective } from "src/app/shared/directives/button-loading.directive";
import { TagCheckedProjectsButtonComponent } from "src/app/shared/components/tag-checked-projects-button/tag-checked-projects-button.component";
import { UtilityFunctionsService } from "src/app/services/utility-functions.service";

@Component({
    selector: "project-grid",
    standalone: true,
    imports: [WADNRGridComponent, ButtonLoadingDirective, TagCheckedProjectsButtonComponent],
    templateUrl: "./project-grid.component.html",
    changeDetection: ChangeDetectionStrategy.Eager,
    styleUrls: ["./project-grid.component.scss"],
})
export class ProjectGridComponent implements OnInit {
    @Input() public rowData: ProjectGridRow[] | null = null;
    @Input() public downloadFileName: string = "projects";
    @Input() public excelDownloadUrl: string | null = null;
    @Input() public showTagging: boolean = false;
    @Input() public fullscreenTitle: string = "Projects";

    @Output() public tagged = new EventEmitter<void>();

    // selected rows from the grid
    public selectedRows: ProjectGridRow[] = [];

    public columnDefs: ColDef<ProjectGridRow>[] = [];
    public isDownloading = signal(false);

    constructor(private utilityFunctions: UtilityFunctionsService) {}

    onSelectionChanged(event: any): void {
        this.selectedRows = event.api?.getSelectedRows() || [];
    }

    onTagged(): void {
        this.tagged.emit();
    }

    onDownloadExcel(): void {
        if (this.excelDownloadUrl) {
            this.isDownloading.set(true);
            this.utilityFunctions.downloadExcel(this.excelDownloadUrl, this.downloadFileName + ".xlsx")
                .pipe(finalize(() => this.isDownloading.set(false)))
                .subscribe();
        }
    }

    ngOnInit(): void {
        this.columnDefs = this.createDefaultColumnDefs();
    }

    private createDefaultColumnDefs(): ColDef[] {
        return [
            this.utilityFunctions.createLinkColumnDef("FHT Project Number", "FhtProjectNumber", "ProjectID", {
                InRouterLink: "/projects/",
                FieldDefinitionType: "FhtProjectNumber",
            }),
            this.utilityFunctions.createLinkColumnDef("Project Name", "ProjectName", "ProjectID", { InRouterLink: "/projects/", FieldDefinitionType: "ProjectName" }),
            this.utilityFunctions.createBasicColumnDef("Project Type", "ProjectType.ProjectTypeName", {
                FieldDefinitionType: "ProjectType",
                CustomDropdownFilterField: "ProjectType.ProjectTypeName",
            }),
            this.utilityFunctions.createBasicColumnDef("Project Stage", "ProjectStage.ProjectStageName", {
                FieldDefinitionType: "ProjectStage",
                CustomDropdownFilterField: "ProjectStage.ProjectStageName",
            }),
            this.utilityFunctions.createDecimalColumnDef("Completed Treatment Acres (not footprint acres)", "TotalTreatedAcres", {
                MaxDecimalPlacesToDisplay: 2,
                Width: 160,
                FieldDefinitionType: "ProjectTotalCompletedTreatmentAcres",
                FieldDefinitionLabelOverride: "Completed Treatment Acres (not footprint acres)",
            }),
            this.utilityFunctions.createBasicColumnDef("Lead Implementer Organization", "LeadImplementerOrganization.OrganizationName", {
                CustomDropdownFilterField: "LeadImplementerOrganization.OrganizationName",
            }),
            this.utilityFunctions.createMultiLinkColumnDef("Programs", "Programs", "ProgramID", "ProgramName", { InRouterLink: "/programs/", FieldDefinitionType: "Program" }),
            this.utilityFunctions.createBasicColumnDef("Associated Priority Landscape", "PriorityLandscape.PriorityLandscapeName", {
                FieldDefinitionType: "PriorityLandscape",
                FieldDefinitionLabelOverride: "Associated Priority Landscape",
                CustomDropdownFilterField: "PriorityLandscape.PriorityLandscapeName",
            }),
            this.utilityFunctions.createBasicColumnDef("Associated County", "County.CountyName", {
                FieldDefinitionType: "County",
                FieldDefinitionLabelOverride: "Associated County",
                CustomDropdownFilterField: "County.CountyName",
            }),
        ];
    }
}
