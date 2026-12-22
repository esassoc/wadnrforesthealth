// Full lint config, run by ng lint. It came from an automated TSLint conversion, so it is stricter than the code it checks.
const angularEslint = require("@angular-eslint/eslint-plugin");
const tsEslint = require("@typescript-eslint/eslint-plugin");
const prettierConfig = require("eslint-config-prettier");
const jsdoc = require("eslint-plugin-jsdoc");
const preferArrow = require("eslint-plugin-prefer-arrow");
// Template accessibility rules, also run on their own by the /audit-a11y skill.
const a11yConfig = require("./eslint.a11y.config");
// The sanitize-before-bypass rule is shared with eslint.sanitizer.config.js, the CI gate that runs only that rule.
const sanitizerRule = require("./eslint.sanitizer-rule");

const tsFiles = ["**/*.ts"];

/** @type {import("eslint").Linter.Config[]} */
module.exports = [
    { linterOptions: { reportUnusedDisableDirectives: "off" } },
    ...tsEslint.configs["flat/recommended-type-checked"].map((config) => ({ ...config, files: tsFiles })),
    { ...prettierConfig, files: tsFiles },
    {
        files: tsFiles,
        languageOptions: {
            parserOptions: { project: "tsconfig.json", tsconfigRootDir: __dirname },
        },
        plugins: {
            "@angular-eslint": angularEslint,
            jsdoc,
            "prefer-arrow": preferArrow,
        },
        rules: {
            "@angular-eslint/component-class-suffix": "error",
            "@angular-eslint/directive-class-suffix": "error",
            "@angular-eslint/no-input-rename": "error",
            "@angular-eslint/no-inputs-metadata-property": "error",
            "@angular-eslint/no-output-on-prefix": "error",
            "@angular-eslint/no-output-rename": "error",
            "@angular-eslint/no-outputs-metadata-property": "error",
            "@angular-eslint/use-lifecycle-interface": "error",
            "@angular-eslint/use-pipe-transform-interface": "error",
            "@typescript-eslint/adjacent-overload-signatures": "error",
            "@typescript-eslint/array-type": "off",
            "@typescript-eslint/consistent-type-assertions": "error",
            "@typescript-eslint/dot-notation": "error",
            "@typescript-eslint/explicit-member-accessibility": [
                "off",
                {
                    "accessibility": "explicit"
                }
            ],
            "@typescript-eslint/member-ordering": "error",
            "@typescript-eslint/naming-convention": "off",
            "@typescript-eslint/no-empty-function": "off",
            "@typescript-eslint/no-empty-interface": "error",
            "@typescript-eslint/no-explicit-any": "off",
            "@typescript-eslint/no-inferrable-types": [
                "error",
                {
                    "ignoreParameters": true
                }
            ],
            "@typescript-eslint/no-misused-new": "error",
            "@typescript-eslint/no-namespace": "error",
            "@typescript-eslint/no-non-null-assertion": "error",
            "@typescript-eslint/no-shadow": [
                "error",
                {
                    "hoist": "all"
                }
            ],
            "@typescript-eslint/no-unused-expressions": "error",
            "@typescript-eslint/no-use-before-define": "off",
            "@typescript-eslint/no-var-requires": "off",
            "@typescript-eslint/prefer-for-of": "error",
            "@typescript-eslint/prefer-function-type": "error",
            "@typescript-eslint/prefer-namespace-keyword": "error",
            "@typescript-eslint/triple-slash-reference": [
                "error",
                {
                    "path": "always",
                    "types": "prefer-import",
                    "lib": "always"
                }
            ],
            "@typescript-eslint/unified-signatures": "error",
            "arrow-body-style": "error",
            "arrow-parens": [
                "off",
                "always"
            ],
            "comma-dangle": "off",
            "complexity": "off",
            "constructor-super": "error",
            "curly": "error",
            "dot-notation": "error",
            "eol-last": "error",
            "eqeqeq": [
                "error",
                "smart"
            ],
            "guard-for-in": "error",
            "id-denylist": [
                "error",
                "any",
                "Number",
                "number",
                "String",
                "string",
                "Boolean",
                "boolean",
                "Undefined",
                "undefined"
            ],
            "id-match": "error",
            "indent": "error",
            "jsdoc/check-alignment": "error",
            "jsdoc/check-indentation": "error",
            "jsdoc/no-types": "error",
            "max-classes-per-file": "off",
            "max-len": [
                "error",
                {
                    "code": 140
                }
            ],
            "new-parens": "error",
            "no-bitwise": "error",
            "no-caller": "error",
            "no-cond-assign": "error",
            "no-console": [
                "error",
                {
                    "allow": [
                        "log",
                        "warn",
                        "dir",
                        "timeLog",
                        "assert",
                        "clear",
                        "count",
                        "countReset",
                        "group",
                        "groupEnd",
                        "table",
                        "dirxml",
                        "error",
                        "groupCollapsed",
                        "Console",
                        "profile",
                        "profileEnd",
                        "timeStamp",
                        "context"
                    ]
                }
            ],
            "no-debugger": "error",
            "no-empty": "off",
            "no-empty-function": "off",
            "no-eval": "error",
            "no-fallthrough": "error",
            "no-invalid-this": "off",
            "no-multiple-empty-lines": "off",
            "no-new-wrappers": "error",
            "no-restricted-imports": [
                "error",
                "rxjs/Rx"
            ],
            "no-shadow": "error",
            "no-throw-literal": "error",
            "no-trailing-spaces": "error",
            "no-undef-init": "error",
            "no-underscore-dangle": "error",
            "no-unsafe-finally": "error",
            "no-unused-expressions": "error",
            "no-unused-labels": "error",
            "no-use-before-define": "off",
            "no-var": "error",
            "object-shorthand": "error",
            "one-var": [
                "error",
                "never"
            ],
            "prefer-arrow/prefer-arrow-functions": "error",
            "prefer-const": "error",
            "quote-props": [
                "error",
                "as-needed"
            ],
            "quotes": "error",
            "radix": "error",
            "semi": "error",
            "space-before-function-paren": [
                "error",
                {
                    "anonymous": "never",
                    "asyncArrow": "always",
                    "named": "never"
                }
            ],
            "spaced-comment": [
                "error",
                "always",
                {
                    "markers": [
                        "/"
                    ]
                }
            ],
            "use-isnan": "error",
            "valid-typeof": "off",
        },
    },
    ...a11yConfig,
    // No bypassSecurityTrust* outside src/app/shared/helpers/sanitize-html.ts; see eslint.sanitizer-rule.js.
    sanitizerRule,
];
