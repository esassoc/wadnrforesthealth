// HTML fixtures and expected output are written whole, as template literals (their attributes are double-quoted),
// so they are compared exactly; wrapping them to the line limit would make them harder to read.
/* eslint-disable quotes, max-len */
import { SecurityContext } from "@angular/core";
import { TestBed } from "@angular/core/testing";
import { DomSanitizer } from "@angular/platform-browser";
import { beforeEach, describe, expect, it } from "vitest";
import { httpOrAppRelativeUrl, sanitizeHtml, sanitizeMapLegendHtml, trustHttpResourceUrl } from "src/app/shared/helpers/sanitize-html";
import { TrustHtmlPipe } from "./trust-html.pipe";

describe("TrustHtmlPipe", () => {
    let domSanitizer: DomSanitizer;
    let pipe: TrustHtmlPipe;

    // Unwraps the SafeHtml the pipe returns: sanitize() hands back a bypass value's string untouched.
    const render = (html: string | null | undefined): string => domSanitizer.sanitize(SecurityContext.HTML, pipe.transform(html)) ?? "";

    beforeEach(() => {
        domSanitizer = TestBed.inject(DomSanitizer);
        pipe = new TrustHtmlPipe(domSanitizer);
    });

    it("drops dialog elements", () => {
        expect(render(`<dialog open style="width: 100vw; height: 100vh">x</dialog><p>ok</p>`)).not.toContain("dialog");
    });

    it("drops data attributes", () => {
        expect(render(`<a href="#" data-bs-dismiss="alert" data-bs-target="body">x</a>`)).not.toContain("data-bs");
    });

    it("keeps CSS table borders and spacing", () => {
        const result = render(`<table style="border: 1px solid rgb(0, 0, 0); border-spacing: 2px;"><tbody><tr><td>c</td></tr></tbody></table>`);

        expect(result).toContain("border-spacing: 2px");
        expect(result).toContain("solid");
    });

    it("strips script tags", () => {
        expect(render("<p>Hello</p><script>alert(1)</script>")).toBe("<p>Hello</p>");
    });

    it("strips event handlers", () => {
        const result = render(`<img src="https://example.com/x.png" onerror="alert(1)"><p onclick="alert(2)">Hi</p>`);

        expect(result).not.toContain("onerror");
        expect(result).not.toContain("onclick");
        expect(result).toContain(`src="https://example.com/x.png"`);
    });

    it("strips javascript: URLs", () => {
        expect(render(`<a href="javascript:alert(1)">click</a>`)).toBe("<a>click</a>");
    });

    // DOMPurify keeps the text inside a removed form control; the fixture has none so the result reads clearly.
    it("strips iframes, objects, embeds, form controls and style blocks", () => {
        const result = render(
            `<iframe src="https://example.com"></iframe><object data="https://example.com/x"></object><embed src="https://example.com/x">` +
                `<form action="https://example.com"><fieldset><legend></legend><label></label><input name="password">` +
                `<select><optgroup><option></option></optgroup></select><textarea></textarea><button></button></fieldset></form>` +
                `<style>body{display:none}</style><p>ok</p>`
        );

        expect(result).toBe("<p>ok</p>");
    });

    it("keeps only the inline CSS the editor writes", () => {
        const result = render(
            `<a href="https://example.com/" style="position: fixed; top: 0; left: 0; width: 100vw; z-index: 2147483647">x</a>` +
                `<p style="background-image: url(https://example.com/x.png); background-color: url(https://example.com/x.png)">y</p>` +
                `<p style="text-align: center; padding-left: 40px;"><span style="text-decoration: underline;">u</span></p>`
        );

        expect(result).toBe(
            `<a href="https://example.com/" style="width: 100vw;">x</a><p>y</p>` +
                `<p style="text-align: center; padding-left: 40px;"><span style="text-decoration: underline;">u</span></p>`
        );
    });

    // The table cell dialog writes the padding shorthand.
    it("keeps table cell padding", () => {
        const html = `<table><tbody><tr><td style="padding: 8px;">a</td></tr></tbody></table>`;

        expect(render(html)).toBe(html);
    });

    it("drops classes other than language-* on code blocks", () => {
        const result = render(`<a class="modal-backdrop" href="https://example.com/">x</a><pre class="language-sql overlay"><code class="language-sql spinner">select 1</code></pre>`);

        expect(result).toBe(`<a href="https://example.com/">x</a><pre class="language-sql"><code class="language-sql">select 1</code></pre>`);
    });

    it("adds rel=noopener to any targeted link", () => {
        expect(render(`<a href="https://example.com/" target="_BLANK" rel="opener">x</a>`)).toBe(`<a href="https://example.com/" target="_BLANK" rel="noopener noreferrer">x</a>`);
        expect(render(`<a href="https://example.com/" target="help">x</a>`)).toBe(`<a href="https://example.com/" target="help" rel="noopener noreferrer">x</a>`);
    });

    it("keeps only raster data: images", () => {
        expect(render(`<img src="data:image/svg+xml;base64,PHN2Zz4=" alt="a">`)).toBe(`<img alt="a">`);
        expect(render(`<video src="data:video/mp4;base64,AAAA"></video>`)).toBe(`<video></video>`);
        expect(render(`<img src="data:image/webp;base64,UklGRg==">`)).toBe(`<img src="data:image/webp;base64,UklGRg==">`);
    });

    it("drops id, name and srcset", () => {
        const result = render(
            `<div id="dropdown-host"><a name="cookie" href="https://example.com/">x</a>` +
                `<img src="https://example.com/a.png" srcset="https://example.com/a.png 1x, data:image/svg+xml;base64,PHN2Zy8+ 2x" alt="a"></div>`
        );

        expect(result).toBe(`<div><a href="https://example.com/">x</a><img src="https://example.com/a.png" alt="a"></div>`);
    });

    it("keeps text attributes that start with data:", () => {
        expect(render(`<img src="https://example.com/chart.png" alt="Data: monthly rainfall" title="data: 2026">`)).toBe(
            `<img src="https://example.com/chart.png" alt="Data: monthly rainfall" title="data: 2026">`
        );
    });

    it("keeps rich-text formatting", () => {
        const html =
            `<h2>Title</h2>` +
            `<p style="text-align: center;"><strong>bold</strong> <em>italic</em> <s>strike</s></p>` +
            `<ul><li>one</li></ul>` +
            `<blockquote><p>quote</p></blockquote>` +
            `<table style="width: 100%; border-collapse: collapse;" border="1"><tbody><tr>` +
            `<td style="width: 50%; vertical-align: top; background-color: rgb(236, 240, 241);" colspan="2">cell</td></tr></tbody></table>` +
            `<img style="float: left;" src="data:image/png;base64,iVBORw0KGgo=" alt="pasted" width="200" height="100">`;

        expect(render(html)).toBe(html);
    });

    it("keeps links, mailto: and tel:", () => {
        const result = render(`<a href="https://example.com/" target="_blank">site</a> <a href="mailto:help@example.com">mail</a> <a href="tel:+13605550100">call</a>`);

        expect(result).toBe(
            `<a href="https://example.com/" target="_blank" rel="noopener noreferrer">site</a> <a href="mailto:help@example.com">mail</a> <a href="tel:+13605550100">call</a>`
        );
    });

    it("keeps the markup confirm messages are written with", () => {
        const message = `Are you sure you want to delete interaction/event "<strong>Site visit</strong>"? Click <a href="/project-types/1">here</a>.`;

        expect(render(message)).toBe(message);
    });

    it("renders null and undefined as empty", () => {
        expect(render(null)).toBe("");
        expect(render(undefined)).toBe("");
    });
});

describe("sanitizeHtml", () => {
    it("drops data: URLs outside images", () => {
        expect(sanitizeHtml(`<a href="data:text/html,<script>alert(1)</script>">x</a>`)).toBe("<a>x</a>");
    });
});

describe("sanitizeMapLegendHtml", () => {
    it("keeps the component classes, swatch styles, marker image and scoped-style attributes of a rendered legend", () => {
        const legend =
            `<div _ngcontent-ng-c123="" class="feature-layer__legend-item">` +
            `<span _ngcontent-ng-c123="" class="feature-layer__swatch" style="border: 2px solid rgb(51, 136, 255);">` +
            `<img _ngcontent-ng-c123="" class="feature-layer__marker" alt="" src="data:image/svg+xml;base64,PHN2Zz4=">` +
            `</span></div>`;

        expect(sanitizeMapLegendHtml(legend)).toBe(legend);
    });

    it("keeps ids, as before", () => {
        expect(sanitizeMapLegendHtml(`<div id="legend-1" class="legend"><span>x</span></div>`)).toBe(`<div id="legend-1" class="legend"><span>x</span></div>`);
    });

    it("still strips script, event handlers and javascript: URLs", () => {
        expect(sanitizeMapLegendHtml(`<div style="width:8px" onmouseover="alert(1)"><script>alert(2)</script><a href="javascript:alert(3)">x</a></div>`)).toBe(
            `<div style="width:8px"><a>x</a></div>`
        );
    });
});

describe("trustHttpResourceUrl", () => {
    it("accepts http(s) and app-relative URLs", () => {
        expect(httpOrAppRelativeUrl("https://example.com/chart")).toBe("https://example.com/chart");
        expect(httpOrAppRelativeUrl("http://example.com/chart")).toBe("http://example.com/chart");
        expect(httpOrAppRelativeUrl("/api/file-resources/abc")).toBe("/api/file-resources/abc");
    });

    it("refuses script, data: and protocol-relative URLs", () => {
        expect(httpOrAppRelativeUrl("javascript:alert(1)")).toBeNull();
        expect(httpOrAppRelativeUrl(" JavaScript:alert(1)")).toBeNull();
        expect(httpOrAppRelativeUrl("data:text/html,<script>alert(1)</script>")).toBeNull();
        expect(httpOrAppRelativeUrl("//evil.example.com/x")).toBeNull();
        expect(httpOrAppRelativeUrl("/\\evil.example.com/x")).toBeNull();
        expect(httpOrAppRelativeUrl("relative/path")).toBeNull();
        expect(httpOrAppRelativeUrl(null)).toBeNull();
    });

    it("marks only accepted URLs trusted", () => {
        const domSanitizer = TestBed.inject(DomSanitizer);

        expect(trustHttpResourceUrl(domSanitizer, "javascript:alert(1)")).toBeNull();
        expect(domSanitizer.sanitize(SecurityContext.RESOURCE_URL, trustHttpResourceUrl(domSanitizer, "https://example.com/x"))).toBe("https://example.com/x");
    });
});
