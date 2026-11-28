# 13 — Dependencies

**Purpose:** why each dependency exists and what rejections to remember.

**Confidence note:** verified against specs `2c3edff`, api `b4a1776`, android `7b7754e`, web `e5ccb8f` on 2026-11-12. No manifests exist; stack is "TO BE DECIDED" in all three READMEs. The code wins (see 16).

## Policy (proposed)

Each dependency gets a row: reason, upgrade traps, alternatives rejected. Record in the same change that adds it. *Miss → nobody knows why it is there and nobody dares remove it.*

| Dependency | Reason | Traps | Rejected alternatives |
|---|---|---|---|
| Supabase (**unverified**) | named in api/CLAUDE.md | — | — |

Commit scope for dependency bumps: `deps`.

## Web (added 2026-11-28, `silver-sentinel-web/package.json`)

| Dependency | Reason | Traps | Rejected alternatives |
|---|---|---|---|
| Node.js 24 LTS, Yarn 4 via Corepack | Requested stack | Run `corepack enable` once | npm |
| nuxt, vue, vue-router | Web framework, prerendering | Writes its own sessionStorage keys; recheck the Cookie Policy on upgrade | — |
| vitest, @nuxt/test-utils, @vue/test-utils, happy-dom | Unit and component tests | — | — |
| typescript (~6.0), vue-tsc, @types/node | Typecheck | TypeScript 7 not tried | — |
| Vercel (Hobby) | Web hosting | Server functions capped at 10 s here | — |
