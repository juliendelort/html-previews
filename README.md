# html-previews

## Page expiry

Pages expire 30 days after their last change. Every day, the "Expire old preview pages" workflow moves
each page that has not changed for 30 days into `_unpublished/`. GitHub Pages does not serve that folder,
so the page's link returns 404, but the file stays in the repo.

A page is a top-level `.html` file, or a top-level folder with an `index.html` (the whole folder moves).

- **Extend a page:** commit any change to it. Its 30 days start again from that commit.
- **Keep a page for good:** add its name (`my-page.html` or `my-page`) to `_keep-published.txt`.
- **Restore a page:** move it back to the top of the repo, e.g. `git mv _unpublished/my-page.html .`, and
  push. It is published again and gets a new 30 days.
- **See what would expire:** run the workflow by hand from the Actions tab. Manual runs are a dry run
  unless you untick "Dry run".

GitHub turns off scheduled workflows after 60 days without activity in a public repo. The "Keep page
expiry enabled" workflow turns the daily one back on at every push to `main`, including after it was
turned off by hand. To stop expiry for good, delete `.github/workflows/expire-pages.yml`.
