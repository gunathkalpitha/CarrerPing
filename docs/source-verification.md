# Source verification — 6 December 2026

Checked directly with HTTPS GET from this environment before implementation:

| Endpoint | Result | Decision |
| --- | --- | --- |
| [robots.txt](https://jobseeker.lk/robots.txt) | HTTP 200, text/plain | Wildcard rules permit the API, feeds and category paths. A specific plugin JSON file is disallowed. |
| [WordPress posts](https://jobseeker.lk/wp-json/wp/v2/posts?per_page=5) | HTTP 200, application/json | Primary source; use GMT dates, embedded terms and API-selected categories. |
| [IT feed](https://jobseeker.lk/category/it-jobs/feed/) | HTTP 200, application/rss+xml | First fallback. |
| [Categories](https://jobseeker.lk/wp-json/wp/v2/categories?per_page=100) | HTTP 200, application/json | IT Jobs=7, Internship=62, Remote Work opportunity=17. Discover IDs rather than hardcode them. |
| [IT listing](https://jobseeker.lk/category/it-jobs/) | HTTP 200, text/html | Verified CoverNews `#main article`, `.article-title a`, `.post-description`, `.cat-links a` selectors. |
| [Full vacancy](https://jobseeker.lk/software-engineer-intern-27/) | HTTP 200, text/html | `.entry-content` has text and application phone numbers. |
| [Terms](https://jobseeker.lk/terms-conditions/) | HTTP 200, text/html | Personal access subject to restrictions on copying/redistribution. Keep fixtures for personal development; do not publish a content feed. |

No challenge was returned. Server behavior can change; the app refreshes robots weekly and stops access on blocked paths or challenge/rate-limit responses. Initial policy failures fail closed. A separate automated smoke test also passed using the app's actual REST query, category discovery and User-Agent.

REST polls the 20 newest posts in the selected category union. Feed/HTML fallback uses a dedicated page for one selected category, otherwise the global first page. A global fallback can miss category posts during high site-wide traffic. Diagnostics identifies the active source. First-page polling cannot recover every post published during long offline periods; pagination is outside this MVP.

Fixtures are from one day across three listing contexts. They do **not** meet the report's gate for captures from three different days. Capture later days and refresh after layout changes.
