import { AsyncPipe } from "@angular/common";
import { AfterViewChecked, Component, DestroyRef, OnInit, ViewChild, inject, ChangeDetectionStrategy } from "@angular/core";
import { takeUntilDestroyed } from "@angular/core/rxjs-interop";
import { FormsModule } from "@angular/forms";
import { DomSanitizer, SafeHtml } from "@angular/platform-browser";
import { trustSanitizedHtml } from "src/app/shared/helpers/sanitize-html";
import { ActivatedRoute } from "@angular/router";
import { EditorComponent, TINYMCE_SCRIPT_SRC } from "@tinymce/tinymce-angular";
import { Feature } from "geojson";
import { Map } from "leaflet";
import { BehaviorSubject, Observable, combineLatest, distinctUntilChanged, filter, map, shareReplay, switchMap } from "rxjs";
import { toLoadingState } from "src/app/shared/interfaces/page-loading.interface";
import { BreadcrumbComponent } from "src/app/shared/components/breadcrumb/breadcrumb.component";
import { PageHeaderComponent } from "src/app/shared/components/page-header/page-header.component";
import { CountyService } from "src/app/shared/generated/api/county.service";
import { CountyDetail } from "src/app/shared/generated/model/county-detail";
import { ProjectCountyDetailGridRow } from "src/app/shared/generated/model/project-county-detail-grid-row";
import { WADNRMapComponent } from "src/app/shared/components/leaflet/wadnr-map/wadnr-map.component";
import { CountiesLayerComponent } from "src/app/shared/components/leaflet/layers/counties-layer/counties-layer.component";
import { PriorityLandscapesLayerComponent } from "src/app/shared/components/leaflet/layers/priority-landscapes-layer/priority-landscapes-layer.component";
import { DNRUplandRegionsLayerComponent } from "src/app/shared/components/leaflet/layers/dnr-upland-regions-layer/dnr-upland-regions-layer.component";
import { OverlayMode } from "src/app/shared/components/leaflet/layers/generic-wms-wfs-layer/overlay-mode.enum";
import { MAP_LAYER_SORT_ORDER } from "src/app/shared/models/map-layer-sort-order";
import { ExternalMapLayersComponent } from "src/app/shared/components/leaflet/layers/external-map-layers/external-map-layers.component";
import { GenericFeatureCollectionLayerComponent } from "src/app/shared/components/leaflet/layers/generic-feature-collection-layer/generic-feature-collection-layer.component";
import { MapAreaInfoPopupComponent } from "src/app/shared/components/leaflet/map-area-info-popup/map-area-info-popup.component";
import { MapAreaPopupService } from "src/app/shared/services/map-area-popup.service";
import { IFeature } from "src/app/shared/generated/model/i-feature";
import { WADNRGridComponent } from "src/app/shared/components/wadnr-grid/wadnr-grid.component";
import { LoadingDirective } from "src/app/shared/directives/loading.directive";
import { ButtonLoadingDirective } from "src/app/shared/directives/button-loading.directive";
import { IconComponent } from "src/app/shared/components/icon/icon.component";
import { UtilityFunctionsService } from "src/app/services/utility-functions.service";
import { AuthenticationService } from "src/app/services/authentication.service";
import { AlertService } from "src/app/shared/services/alert.service";
import { Alert } from "src/app/shared/models/alert";
import { AlertContext } from "src/app/shared/models/enums/alert-context.enum";
import TinyMCEHelpers from "src/app/shared/helpers/tiny-mce-helpers";
import { ColDef } from "ag-grid-community";

@Component({
    selector: "county-detail",
    standalone: true,
    imports: [
        PageHeaderComponent,
        AsyncPipe,
        BreadcrumbComponent,
        WADNRMapComponent,
        CountiesLayerComponent,
        PriorityLandscapesLayerComponent,
        DNRUplandRegionsLayerComponent,
        ExternalMapLayersComponent,
        GenericFeatureCollectionLayerComponent,
        MapAreaInfoPopupComponent,
        WADNRGridComponent,
        LoadingDirective,
        ButtonLoadingDirective,
        IconComponent,
        EditorComponent,
        FormsModule,
    ],
    providers: [{ provide: TINYMCE_SCRIPT_SRC, useValue: "tinymce/tinymce.min.js" }],
    templateUrl: "./county-detail.component.html",
    changeDetection: ChangeDetectionStrategy.Eager,
    styleUrls: ["./county-detail.component.scss"],
})
export class CountyDetailComponent implements OnInit, AfterViewChecked {
    public countyID$: Observable<number>;
    public county$: Observable<CountyDetail>;
    public countyContentSafeHtml$: Observable<SafeHtml>;
    public hasContent$: Observable<boolean>;
    public showBasics$: Observable<boolean>;
    public projects$: Observable<ProjectCountyDetailGridRow[]>;
    public projectsIsLoading$: Observable<boolean>;
    public projectFeatures$: Observable<IFeature[]>;

    public map: Map;
    public layerControl: L.Control.Layers;
    public mapIsReady: boolean = false;
    public highlightedCountyLayerMode = OverlayMode.Single;
    public allCountiesLayerMode = OverlayMode.ReferenceOnly;
    public OverlayMode = OverlayMode;
    public MapLayerSortOrder = MAP_LAYER_SORT_ORDER;
    public columnDefs: ColDef<ProjectCountyDetailGridRow>[] = [];
    public pinnedTotalsRow = {
        fields: ["EstimatedTotalCost", "TotalAmount"],
        filteredOnly: true,
    };

    @ViewChild("tinyMceEditor") tinyMceEditor: EditorComponent;
    public tinyMceConfig: object;

    private isEditingSubject = new BehaviorSubject<boolean>(false);
    public isEditing$ = this.isEditingSubject.asObservable();

    private isSavingSubject = new BehaviorSubject<boolean>(false);
    public isSaving$ = this.isSavingSubject.asObservable();

    private refreshContentSubject = new BehaviorSubject<void>(undefined);

    public editedContent: string = "";

    public canEdit$ = this.authenticationService.currentUserSetObservable.pipe(
        map((user) => this.authenticationService.canManagePageContent(user))
    );

    private destroyRef = inject(DestroyRef);

    constructor(
        private route: ActivatedRoute,
        private countyService: CountyService,
        private utilityFunctions: UtilityFunctionsService,
        private authenticationService: AuthenticationService,
        private sanitizer: DomSanitizer,
        private alertService: AlertService,
        private mapAreaPopupService: MapAreaPopupService
    ) {}

    ngAfterViewChecked(): void {
        if (this.tinyMceEditor && !this.tinyMceConfig) {
            this.tinyMceConfig = TinyMCEHelpers.DefaultInitConfig(this.tinyMceEditor);
        }
    }

    ngOnInit(): void {
        this.countyID$ = this.route.paramMap.pipe(
            map((p) => (p.get("countyID") ? Number(p.get("countyID")) : null)),
            filter((countyID): countyID is number => countyID != null && !Number.isNaN(countyID)),
            distinctUntilChanged(),
            shareReplay({ bufferSize: 1, refCount: true })
        );

        this.county$ = this.refreshContentSubject.pipe(
            switchMap(() => this.countyID$),
            switchMap((countyID) => this.countyService.getCounty(countyID)),
            shareReplay({ bufferSize: 1, refCount: true })
        );

        this.countyContentSafeHtml$ = this.county$.pipe(
            map((c) => trustSanitizedHtml(this.sanitizer, c?.CountyContent))
        );

        this.hasContent$ = this.county$.pipe(
            map((c) => !!c?.CountyContent && c.CountyContent.trim().length > 0)
        );

        this.showBasics$ = combineLatest([this.canEdit$, this.hasContent$]).pipe(
            map(([canEdit, hasContent]) => canEdit || hasContent)
        );

        this.projects$ = this.countyID$.pipe(
            switchMap((countyID) => this.countyService.listProjectsForCountyIDCounty(countyID)),
            shareReplay({ bufferSize: 1, refCount: true })
        );

        this.projectFeatures$ = this.countyID$.pipe(
            switchMap((countyID) => this.countyService.listProjectsFeatureCollectionForCountyIDCounty(countyID)),
            shareReplay({ bufferSize: 1, refCount: true })
        );

        this.projectsIsLoading$ = toLoadingState(this.projects$);

        this.columnDefs = [
            this.utilityFunctions.createLinkColumnDef("FHT Project Number", "FhtProjectNumber", "ProjectID", {
                InRouterLink: "/projects/",
                FieldDefinitionType: "FhtProjectNumber",
            }),
            this.utilityFunctions.createLinkColumnDef("Project", "ProjectName", "ProjectID", {
                InRouterLink: "/projects/",
                FieldDefinitionType: "ProjectName",
            }),
            this.utilityFunctions.createLinkColumnDef("Primary Contact Organization", "PrimaryContactOrganization.OrganizationName", "PrimaryContactOrganization.OrganizationID", {
                InRouterLink: "/organizations/",
                FieldDefinitionType: "PrimaryContactOrganization",
                CustomDropdownFilterField: "PrimaryContactOrganization.OrganizationName",
            }),
            this.utilityFunctions.createBasicColumnDef("Project Stage", "ProjectStage.ProjectStageName", {
                FieldDefinitionType: "ProjectStage",
                CustomDropdownFilterField: "ProjectStage.ProjectStageName",
            }),
            this.utilityFunctions.createDateColumnDef("Initiation Date", "ProjectInitiationDate", "M/d/yyyy", {
                FieldDefinitionType: "ProjectInitiationDate",
            }),
            this.utilityFunctions.createDateColumnDef("Expiration Date", "ExpirationDate", "M/d/yyyy", {
                FieldDefinitionType: "ExpirationDate",
            }),
            this.utilityFunctions.createDateColumnDef("Completion Date", "CompletionDate", "M/d/yyyy", {
                FieldDefinitionType: "CompletionDate",
            }),
            this.utilityFunctions.createCurrencyColumnDef("Estimated Total Cost", "EstimatedTotalCost", {
                MaxDecimalPlacesToDisplay: 0,
                FieldDefinitionType: "EstimatedTotalCost",
            }),
            this.utilityFunctions.createCurrencyColumnDef("Total Amount", "TotalAmount", {
                MaxDecimalPlacesToDisplay: 0,
                FieldDefinitionType: "ProjectFundSourceAllocationRequestTotalAmount",
            }),
            this.utilityFunctions.createBasicColumnDef("Project Description", "ProjectDescription", { FieldDefinitionType: "ProjectDescription" }),
        ];
    }

    handleMapReady(event: any) {
        this.map = event.map;
        this.layerControl = event.layerControl;
        this.mapIsReady = true;
    }

    /** Popup shown when a project location marker is clicked. Area lines weave in via areaMarkerPopupExtra. */
    public projectPopupContentFn = (feature: Feature, latlng: L.LatLng): string | null => {
        const props = feature.properties;
        if (!props) return null;
        const projectID = props["ProjectID"];
        const projectName = props["ProjectName"] ?? projectID;
        return `
            <b>Project:</b> <a href="/projects/${projectID}">${projectName}</a><br>
            <b>Location:</b> ${latlng.lat.toFixed(4)}, ${latlng.lng.toFixed(4)}
        `;
    };

    /** Marker popup addition: weaves the geographic areas (County, plus any visible overlays) before Location. */
    public areaMarkerPopupExtra = async (_feature: Feature, latlng: L.LatLng, baseHtml: string): Promise<string | null> => {
        const lines = await this.mapAreaPopupService.buildAreaLines(this.map, this.layerControl, latlng);
        return lines.length ? this.mapAreaPopupService.weaveBeforeLocation(baseHtml, lines) : null;
    };

    public enterEdit(currentContent: string | null | undefined): void {
        this.editedContent = currentContent ?? "";
        this.isEditingSubject.next(true);
    }

    public cancelEdit(): void {
        this.isEditingSubject.next(false);
    }

    public saveEdit(countyID: number): void {
        this.isSavingSubject.next(true);
        this.countyService
            .updateContentCounty(countyID, { CountyContent: this.editedContent })
            .pipe(takeUntilDestroyed(this.destroyRef))
            .subscribe({
                next: () => {
                    this.isSavingSubject.next(false);
                    this.isEditingSubject.next(false);
                    this.refreshContentSubject.next();
                },
                error: () => {
                    this.isSavingSubject.next(false);
                    this.alertService.pushAlert(new Alert("There was an error updating the County content.", AlertContext.Danger, true));
                },
            });
    }
}
