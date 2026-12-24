---
name: migjet-backend
description: How Migjet gets its data - finding an existing endpoint first, and what to do when a feature needs new backend work. Use when a Migjet feature needs to load, save or send data, when an API call fails, or when someone asks for a backend, API or database change.
---

# Data for Migjet

Migjet uses the same backend as WeBuddhist and the other community apps. A backend change can affect all of them, so make do with what exists.

## 1 Use what exists
1. Search the app: `lib/core/config/api_config.dart` and the `data/` folder of related features. Reuse their datasource or repository if one fits.
2. Search the backend at `../WeBuddhist-Backend` (Python, FastAPI, code in `pecha_api/<area>/`). Refresh it with `git pull` first. It is for reading only: its push address is switched off on purpose.
3. Check the endpoint's sign-in rule, paging, languages and errors in its code, not from memory. Community apps send an `X-Application` header; check whether results depend on it.
4. Can the feature work with data kept on the phone, or by combining two existing calls? Prefer that to new backend work.

This repo is public and the backend is private. Don't copy backend code, internal addresses or keys into this repo, its pull requests or the board.

## 2 Only if nothing fits
Write a short proposal in `../records/plans/<short-name>-api.md`: why existing endpoints don't fit, the endpoint, request, response and errors, who may call it, tables changed, effect on other apps, and how the app behaves until it exists. Use `engineering:system-design` for anything bigger than one endpoint.

**Stop and get a decision.** There are two ways forward:
- **Ask the backend team** to add it to the shared backend. Best when other communities would use it too.
- **Migjet's own fork.** An organization admin must first allow forking of the backend. Never get around that by copying the code into another repo. A fork also needs its own server and test database before a user's phone can reach it.

## 3 Working in the fork, once it exists
- `feat/<name>` branches and small commits, as in `migjet-loop`. Follow the patterns of the nearest `pecha_api/<area>/`.
- Every table change has an Alembic migration that can be undone. Add to the API; don't change or remove what other apps use.
- Tests for success, bad input, not signed in and not allowed. Never test against the live database.
- Run `code-review` and `security-review` on every backend change.
- Release the backend before the app that needs it, and keep the app working when the endpoint is missing.
