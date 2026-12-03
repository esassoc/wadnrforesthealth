import { DomSanitizer, SafeHtml, SafeResourceUrl } from "@angular/platform-browser";
import DOMPurify from "dompurify";

/**
 * The one place that marks HTML, or a resource URL, trusted.
 *
 * Rich text (custom rich text, custom pages, page content, field definitions, county, fund source and priority
 * landscape content, interaction/event descriptions, indicator chart summaries) is rendered with Angular's sanitizer
 * bypassed, so that inline styles and links survive. Bypassing it also bypasses its protection, so every bypass of
 * HTML that came from the database or a user goes through DOMPurify first: formatting is kept, and scripts, event
 * handlers, `javascript:` URLs and non-image `data:` URLs are dropped. The API sanitizes on save as well
 * (WADNR.Common's RichTextSanitizer); this covers content saved before that, and anything that reaches the client
 * another way.
 *
 * Calling `bypassSecurityTrust*` anywhere else is a lint error (see eslint.sanitizer-rule.js).
 */
const purifier = DOMPurify(window);

// Inline CSS: keep only what the TinyMCE editor writes (alignment, indentation, underline, table and image sizing and
// placement, table borders, table-cell shading and padding). Keep in step with RichTextSanitizer.EditorCssProperties on the API.
// Anything else in a style attribute (position: fixed, a page-sized z-index, ...) could lay stored content over the page.
const ALLOWED_CSS_PROPERTIES = [
    "text-align",
    "text-decoration",
    "width",
    "min-width",
    "height",
    "padding",
    "padding-top",
    "padding-right",
    "padding-bottom",
    "padding-left",
    "margin-left",
    "margin-right",
    "float",
    "display",
    "vertical-align",
    "border-spacing",
    "border-collapse",
    "border-width",
    "border-style",
    "border-color",
    "background-color",
];
// Classes: the app's own stylesheets style plenty of class names (overlays and spinners are absolutely positioned
// with a high z-index), so an arbitrary class would undo the inline-CSS limit above. The TinyMCE config sets no class
// lists; the only class kept is `language-*` on code blocks, for syntax highlighting. Every other class is dropped.
const ALLOWED_CLASS = /^language-[a-z0-9_+-]+$/i;
const CODE_ELEMENTS = ["PRE", "CODE"];

// data: URLs: only a base64 raster image in an <img src>, the same rule as the server's RichTextSanitizer.
// DOMPurify on its own allows any data: URL on media elements.
const INLINE_RASTER_IMAGE = /^\s*data:image\/(png|jpe?g|gif|webp);base64,[a-z0-9+/=\s]+$/i;
// Only URL-valued attributes are checked for data: URLs, so alt or title text that happens to start with "data:" is
// left alone. srcset is forbidden outright (below): it holds a list of URLs, and DOMPurify only checks the first one.
const URL_ATTRIBUTES = new Set(["src", "href", "xlink:href", "action", "formaction", "poster", "background", "cite", "longdesc", "data"]);

purifier.addHook("uponSanitizeAttribute", (node, data) => {
    if (data.attrName === "class") {
        const isCodeElement = CODE_ELEMENTS.includes(node.nodeName);
        const keptClasses = isCodeElement ? data.attrValue.split(/\s+/).filter((token) => ALLOWED_CLASS.test(token)) : [];
        if (keptClasses.length) {
            data.attrValue = keptClasses.join(" ");
        } else {
            data.keepAttr = false;
        }
        return;
    }
    const isInlineRasterImage = node.nodeName === "IMG" && data.attrName === "src" && INLINE_RASTER_IMAGE.test(data.attrValue);
    if (URL_ATTRIBUTES.has(data.attrName) && /^\s*data:/i.test(data.attrValue) && !isInlineRasterImage) {
        data.keepAttr = false;
        return;
    }
    if (data.attrName !== "style") {
        return;
    }
    const probe = document.createElement("span");
    probe.setAttribute("style", data.attrValue);
    const values = new Map(ALLOWED_CSS_PROPERTIES.map((property) => [property, probe.style.getPropertyValue(property)]));
    // A shorthand (padding) that has a value already carries its longhands (padding-left, ...), so they are not
    // written out a second time.
    const coveredByShorthand = (property: string) =>
        ALLOWED_CSS_PROPERTIES.some((shorthand) => property.startsWith(`${shorthand}-`) && values.get(shorthand));
    const kept = [...values]
        .filter(([property, value]) => value && !coveredByShorthand(property) && !/url\s*\(|expression\s*\(/i.test(value))
        .map(([property, value]) => `${property}: ${value};`)
        .join(" ");
    if (kept) {
        data.attrValue = kept;
    } else {
        data.keepAttr = false;
    }
});

// target is allowed for links, so any link with a target (_blank in any case, or a named window) gets
// rel="noopener noreferrer": without it the opened page can navigate this one through window.opener.
const addNoopener = (node: Node) => {
    if (node instanceof Element && node.hasAttribute("target")) {
        node.setAttribute("rel", "noopener noreferrer");
    }
};
purifier.addHook("afterSanitizeAttributes", addNoopener);

// DOMPurify keeps these by default. None is something the rich-text editor produces, and each lets content restyle
// the page or collect input (a fake sign-in form, say). DOMPurify already drops script, iframe, object and embed.
const FORBIDDEN_TAGS = ["style", "form", "input", "button", "select", "option", "optgroup", "textarea", "label", "fieldset", "legend", "dialog"];

const PURIFY_CONFIG = {
    ADD_ATTR: ["target"],
    FORBID_TAGS: FORBIDDEN_TAGS,
    // id and name: the app's global styles target some ids (#dropdown-host is fixed to the viewport at z-index 1060),
    // and both can shadow document properties. The editor writes neither. srcset: see URL_ATTRIBUTES above.
    FORBID_ATTR: ["id", "name", "srcset"],
    // dialog (above): an open <dialog> lays itself over the page. data-* attributes: the editor doesn't write them
    // and the server strips them, but Bootstrap's data API acts on them (data-bs-dismiss can remove an element).
    ALLOW_DATA_ATTR: false,
};

/** Returns `html` with anything that can run script removed. Null and undefined become "". */
export const sanitizeHtml = (html: string | null | undefined): string => {
    if (!html) {
        return "";
    }
    return purifier.sanitize(html, PURIFY_CONFIG);
};

/** Sanitizes `html` with DOMPurify, then marks the result trusted for an `[innerHTML]` binding. */
export const trustSanitizedHtml = (domSanitizer: DomSanitizer, html: string | null | undefined): SafeHtml =>
    domSanitizer.bypassSecurityTrustHtml(sanitizeHtml(html));

// Map legends are not rich text: they are Angular templates the app renders and serializes (map layer components'
// #legend templates, the marker swatches MarkerHelper builds), so they carry component classes, inline swatch styles,
// an SVG marker as a data: image, and the _ngcontent-*/_nghost-* attributes the component's scoped styles match on.
// The rich-text limits above would strip all of that, so legends get DOMPurify's defaults (no script, event handlers
// or javascript: URLs) plus those inert scoping attributes, and no form controls or <style>.
const legendPurifier = DOMPurify(window);
legendPurifier.addHook("uponSanitizeAttribute", (_node, data) => {
    if (/^_ng(content|host)-[a-z0-9-]+$/i.test(data.attrName)) {
        data.forceKeepAttr = true;
    }
});
legendPurifier.addHook("afterSanitizeAttributes", addNoopener);

// The legend markup is the app's own, and its scoped styles may rely on its structure, so it keeps id and name.
const LEGEND_PURIFY_CONFIG = {
    ADD_ATTR: ["target"],
    FORBID_TAGS: FORBIDDEN_TAGS,
};

/** Returns serialized map-legend markup with anything that can run script removed. Null and undefined become "". */
export const sanitizeMapLegendHtml = (html: string | null | undefined): string => {
    if (!html) {
        return "";
    }
    return legendPurifier.sanitize(html, LEGEND_PURIFY_CONFIG);
};

/**
 * Sanitizes map-legend markup the app rendered from its own templates, then marks it trusted. Not for stored or
 * user-entered HTML: use trustSanitizedHtml (or the trustHtml pipe) for that.
 */
export const trustSanitizedMapLegendHtml = (domSanitizer: DomSanitizer, html: string | null | undefined): SafeHtml =>
    domSanitizer.bypassSecurityTrustHtml(sanitizeMapLegendHtml(html));

/**
 * Returns `url` if it is an absolute http(s) URL or an app-relative path ("/..."), and null otherwise (javascript:,
 * data:, protocol-relative "//host", relative paths, unparseable input).
 */
export const httpOrAppRelativeUrl = (url: string | null | undefined): string | null => {
    const trimmed = (url ?? "").trim();
    if (!trimmed) {
        return null;
    }
    if (trimmed.startsWith("/")) {
        return /^\/[^/\\]/.test(trimmed) ? trimmed : null;
    }
    try {
        const protocol = new URL(trimmed).protocol;
        return protocol === "https:" || protocol === "http:" ? trimmed : null;
    } catch {
        return null;
    }
};

/**
 * Marks `url` trusted as a resource URL (an iframe or object src) only if it is an absolute http(s) URL or an
 * app-relative path; anything else gives null, so the element gets no src.
 */
export const trustHttpResourceUrl = (domSanitizer: DomSanitizer, url: string | null | undefined): SafeResourceUrl | null => {
    const checked = httpOrAppRelativeUrl(url);
    return checked ? domSanitizer.bypassSecurityTrustResourceUrl(checked) : null;
};
