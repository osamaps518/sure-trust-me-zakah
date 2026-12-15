import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  // Scrolls to the link's target and focuses it, opening the disclosure it is
  // in, and leaves the page's URL as it is (docs/design-zakah/the-card.md).
  open(event) {
    const target = document.getElementById(event.currentTarget.hash.slice(1));
    if (!target) return;

    const disclosure = target.closest("details");
    if (disclosure) disclosure.open = true;

    event.preventDefault();
    target.scrollIntoView();
    (disclosure?.querySelector("summary") ?? target).focus({ preventScroll: true });
  }
}
