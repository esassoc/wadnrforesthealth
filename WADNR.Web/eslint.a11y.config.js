/**
 * HTML template accessibility rules. eslint.config.js includes them; the /audit-a11y skill runs this file on its own
 * so the audit reports nothing else.
 */
const templatePlugin = require("@angular-eslint/eslint-plugin-template");
const templateParser = require("@angular-eslint/template-parser");

/** @type {import("eslint").Linter.Config[]} */
module.exports = [
    {
        files: ["**/*.html"],
        languageOptions: { parser: templateParser },
        plugins: { "@angular-eslint/template": templatePlugin },
        rules: {
            "@angular-eslint/template/alt-text": "warn",
            "@angular-eslint/template/click-events-have-key-events": "warn",
            "@angular-eslint/template/interactive-supports-focus": "warn",
            "@angular-eslint/template/label-has-associated-control": ["warn", { "controlComponents": ["ng-select"] }],
            "@angular-eslint/template/no-positive-tabindex": "error",
            "@angular-eslint/template/role-has-required-aria": "warn",
            "@angular-eslint/template/valid-aria": "warn",
            "@angular-eslint/template/elements-content": "warn",
            "@angular-eslint/template/no-autofocus": "warn",
            "@angular-eslint/template/table-scope": "warn",
        },
    },
];
