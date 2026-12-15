import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  open(event) {
    const target = document.getElementById(event.currentTarget.hash.slice(1));
    const disclosure = target?.closest("details");
    if (disclosure) disclosure.open = true;
  }

  // Scrolls to the link's target and focuses it, leaving the page's URL as it
  // is: with a hash there, a dialog's reload on close only scrolls
  // (docs/design-zakah/the-card.md).
  jump(event) {
    const target = document.getElementById(event.currentTarget.hash.slice(1));
    if (!target) return;

    event.preventDefault();
    target.scrollIntoView();
    target.focus({ preventScroll: true });
  }
}
