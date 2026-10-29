# CI package local verification — 29 October 2026

**GitHub Actions / Docker / Chromium execution: NOT RUN. This is not a WORLD ENGINE FINAL release.**

Performed against the preserved real inputs, without modifying the application:

- Verified four pinned input sizes/SHA-256 values, ZIP CRC and both current/baseline manifests.
- Extracted 1,358 checkpoint-package files into an isolated test directory and restored only 298 missing baseline files. Current-package files stayed byte-identical during merge.
- Confirmed a same-size, one-byte modification of the validation report is rejected with `Input hash mismatch` before ZIP extraction. The intentional rejection log is included below.
- Ran independent GLB structural checks against both real GLBs: passed. This is not Khronos validation.
- Produced expected.json using real source functions for eight instances of the two new building families, parcel layouts, curb endpoints and safe placement candidates: passed.
- Ran 13 tooling unit tests covering archive path safety, precedence, nested manifest roundtrip, and rejection of incomplete/unsafe final-gate evidence: 13 passed. The fixture data is synthetic and is not browser evidence.
- Node syntax checks for browser.cjs, run.cjs and expected.mjs: passed.
- Python parsing, workflow YAML parsing and `bash -n` on every workflow run block: passed. This is syntax validation, not a live Actions run or complete GitHub schema certification.
- Existing application source, package-lock, eight active GLBs and production build still match preserved hash records.

An initial local syntax-check invocation used paths relative to the wrong working directory and reported module/file-not-found errors. It was corrected and all syntax checks then passed; it did not execute or alter application tests or source.

No npm ci, model regeneration, application source edit, new browser installation, FINAL build or FINAL_SOURCE creation was performed in this local package-preparation session. The workflow is intended to perform its own checks on GitHub before any FINAL archive exists.

## Intentional tamper rejection

The local negative test returned nonzero and `ValueError: Input hash mismatch: WE25_VALIDATION_REPORT.md`. This is the expected rejection, not a passing application/browser test.

## Remaining execution risks

MCR image/profile availability, npm registry access, host sandbox policy, actual UI selectors/timing, WebGL/LOD rendering and screenshot capture remain to be tested by the first authorized Actions run. The workflow stops and uploads evidence when any of them fails; it never downgrades to a different browser, disables Chromium sandbox, or generates a FINAL after an incomplete browser run.
