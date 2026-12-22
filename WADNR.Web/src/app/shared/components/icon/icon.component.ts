import { Component, Input, ChangeDetectionStrategy } from "@angular/core";

@Component({
    selector: "icon",
    imports: [],
    templateUrl: "./icon.component.html",
    changeDetection: ChangeDetectionStrategy.Eager,
    styleUrls: ["./icon.component.scss"],
})
export class IconComponent {
    @Input() icon: typeof IconInterface;
    @Input() enableFontSize: boolean = false;
    @Input() color: string = "inherit";
    @Input() fillOpacity: number;
}

export var IconInterface:
    | "ActivityCenter"
    | "Allocations"
    | "AngleUp"
    | "AngleDown"
    | "ArrowLeft"
    | "Budget"
    | "BulletedList"
    | "Calendar"
    | "CaretDown"
    | "CaretUp"
    | "ChatBubble"
    | "CircleCheckmark"
    | "CircleX"
    | "Configure"
    | "Data"
    | "DataLayers"
    | "Delete"
    | "DownCarrot"
    | "Download"
    | "Drag"
    | "Edit"
    | "EnterFullScreen"
    | "ExitFullScreen"
    | "ExternalLink"
    | "File"
    | "Geography"
    | "Geography-Alt"
    | "GeomanDelete"
    | "GeomanEdit"
    | "GeomanPolygon"
    | "Guide"
    | "FlowArrow"
    | "Inbox"
    | "Info"
    | "Key"
    | "Layout"
    | "Leaf"
    | "LineChart"
    | "Logo"
    | "Manage"
    | "Map"
    | "MapLegend"
    | "MapMarker"
    | "Measurements"
    | "Model"
    | "Parcels"
    | "PDF"
    | "Question"
    | "Resend"
    | "Review"
    | "ReviewApprove"
    | "ReviewReturn"
    | "Search"
    | "Satellite"
    | "Square"
    | "Statistics"
    | "StepComplete"
    | "StepIncomplete"
    | "SupportLogo"
    | "Transactions"
    | "UpArrow"
    | "Upload"
    | "User"
    | "Users"
    | "VerticalMap"
    | "Flag"
    | "Warning"
    | "WaterDrop"
    | "WaterDropFilled"
    | "WaterSupply";
