# Deploy and Host OpenRefine on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/openrefine?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=openrefine)

[OpenRefine](https://github.com/OpenRefine/OpenRefine) is a free, open-source tool for working with messy data: explore it with facets, clean and transform it, reconcile it against Wikidata or other services, and export the result. This template runs OpenRefine 3.10.1 on Railway behind a password, with your projects on a volume.

## About Hosting OpenRefine

OpenRefine was written as a desktop app and has no accounts of its own, so anyone who can reach it can open, change and delete every project. This template puts a password prompt in front of all of it. Open the Railway domain and sign in with `REFINE_USERNAME` (default `admin`) and the generated `REFINE_PASSWORD` from the service's Variables tab. To change the password, edit the variable; Railway redeploys and the old one stops working.

Everyone who has the password shares the same workspace. OpenRefine has no per-user permissions, so give the password only to people who may see and edit all projects.

Projects, import history and settings live on the volume at `/data`. OpenRefine saves changed projects every two minutes and again when Railway stops the service for a redeploy.

## Common Use Cases

- Clean up a spreadsheet export: fix spelling variants with clustering, split and join columns, normalise dates.
- Reconcile names in your data against Wikidata or another reconciliation service and pull in identifiers.
- Prepare a dataset once with a recorded set of steps, then replay those steps on next month's file.

## Dependencies for OpenRefine Hosting

One service and one volume. No database is needed: OpenRefine keeps everything in its workspace directory on the volume.

### Deployment Dependencies

- [OpenRefine documentation](https://openrefine.org/docs)
- [Template source](https://github.com/two-workspaces/openrefine)

### Implementation Details

The image is built from the official Linux release (checksum-verified) on Eclipse Temurin 21. Caddy listens on `PORT` and asks for the password, then passes requests to OpenRefine, which listens only inside the container. Railway's healthcheck uses `/healthz`, which only reports OpenRefine's version.

If `REFINE_USERNAME`, `REFINE_PASSWORD` or `REFINE_MEMORY` is invalid, the domain shows a page naming the setting to fix instead of starting OpenRefine without a password. The deploy logs say the same.

**Memory.** The Java heap is set from the service's memory limit: half of it, or the limit less 384 MB if that is more, between 160 MB and 2 GB. Set `REFINE_MEMORY` (for example `3G`) to choose it yourself. OpenRefine holds open projects in memory, so large files need more: a 0.5 GB service handles files of a few MB; give it 2 GB or more for files with hundreds of thousands of rows. In our tests OpenRefine idled at about 170 MB. With a 0.5 GB limit it handled a 240,000-row project (15 MB CSV) plus an 80,000-row one; a third large project ran the heap out, which fails that one action and leaves OpenRefine running. With 1 GB, four projects totalling 800,000 rows stayed open at about 760 MB. Allow roughly $2 per month for memory when idle, more while large projects are open, plus CPU, storage and traffic.

Reconciliation and "add column by fetching URLs" call outside services over HTTPS, which Railway allows. Extensions you install go in `/data/extensions`.

## Why Deploy OpenRefine on Railway?

Railway gives OpenRefine a public HTTPS domain and a persistent volume, so a team can work on the same projects from any browser without installing Java. Use a single replica with the volume.

This independent community template has no affiliation with the OpenRefine project. OpenRefine is BSD-3-Clause licensed; the wrapper is MIT licensed.
