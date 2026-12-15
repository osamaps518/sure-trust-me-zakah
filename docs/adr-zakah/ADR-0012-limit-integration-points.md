# ADR-0012: Track where zakah touches Sure

## Status

Accepted, 2026-12-13

## Context

Zakah needs a route, a navigation link, a preference and an assistant tool. These belong in files that Sure also uses when zakah is off. A reviewer needs to know where a change could affect someone who never uses the calculator.

## Decision

Use Sure's existing patterns for optional features and keep zakah inactive when disabled. The [architecture test](../../test/architecture/zakah_seams_test.rb) lists the shared files that mention zakah and counts the lines that do. It flags changes to either the files or the counts. It skips files whose paths contain `zakah`.

One change applies to everyone. [Sure's PWA controller](../../app/controllers/pwa_controller.rb) no longer sends a session cookie with the manifest or service worker. A late response could overwrite the session cookie after login and cause the first form submission to fail.

## Alternatives considered

A Rails engine would still need access to Sure's accounts, permissions and navigation. A list in a document could quietly fall behind. Checking filenames alone would miss additions to a file already on the list.

## Consequences

Even a harmless line break can require a count change. The test scans eight directories and misses changes that leave the counts unchanged or never mention zakah, including the cookie fix. Reviewers still need to check behavior with zakah off.

## Revisit when

Zakah is proposed for inclusion in upstream Sure.
