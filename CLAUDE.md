# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is an FAA airport data daily change tracking system designed for pilot cockpit consumption. It ingests data from multiple FAA sources (NASR, NFDD, NOTAMs, Daily DOF, CIFP, d-TPP, Airport Status API), detects conflicts between sources, and generates pilot-readable change briefs delivered to EFBs, ACARS, and dispatch.

## Architecture

The system has three layers:

1. **n8n Agents** — Separate n8n workflow agents per FAA data source, each on its own schedule (daily, 15-min polling, or 28-day AIRAC cycle). A Master Combiner agent merges all staging data, runs conflict detection, and triggers note generation.
2. **PostgreSQL + PostGIS Database** — Stores baseline airport data, daily changes, NOTAMs, obstacles, conflicts, audit history, and generated pilot notes. Schema is in `database/DATABASE_SCHEMA.sql`.
3. **Cockpit Note Generator** — Produces prioritized pilot briefs (CRITICAL/IMPORTANT/INFORMATIONAL) filtered by route, with conflict warnings for unresolved data issues.

## Key Files

- `docs/FAA_AIRPORT_DATA_PLAN.md` — Master planning document: FAA data sources, n8n agent designs, data structuring strategy, delivery channels, Google Maps dashboard design, implementation timeline
- `docs/FAA_DATA_SOURCES_REFERENCE.md` — Complete reference for all 15 FAA data sources: access URLs, API specs, authentication, data formats, field definitions, sample data
- `database/DATABASE_SCHEMA.sql` — Complete PostgreSQL DDL (24 tables, enums, indexes, views, spatial functions). Requires PostgreSQL 15+ with PostGIS and uuid-ossp extensions
- `docs/CONFLICT_RESOLUTION_GUIDE.md` — Manual procedures for resolving 6 conflict types (value mismatch, temporal overlap, source desync, procedure vs obstacle, frequency collision, identifier mismatch)

## Database Commands

```bash
# Initialize database (requires PostgreSQL 15+ with PostGIS)
psql -U <user> -d <dbname> -f database/DATABASE_SCHEMA.sql
```

## Domain Concepts

- **AIRAC cycle**: 28-day international aeronautical data cycle. All baseline data (NASR, CIFP, d-TPP) refreshes on this schedule. 2026 dates are in the plan doc appendix.
- **NFDD**: Daily publication of changes between AIRAC cycles — the primary source for daily tracking.
- **Source priority**: When sources conflict, priority is generally NOTAM > NFDD > NASR for operational data. Full matrix in the plan doc Section 5.2.
- **Conflict blocking**: CRITICAL/HIGH severity conflicts block data from appearing in pilot notes until manually resolved. The `data_conflicts.blocks_pilot_notes` flag controls this.
- **Pilot note categories**: CRITICAL (must-know before departure), IMPORTANT (affects flight planning), INFORMATIONAL (awareness only). Each note item is tagged with `operational_impact`, `change_type`, and `flight_phase`.

## Schema Conventions

- All tables use UUID primary keys (`uuid_generate_v4()`)
- All entities track `source` (data_source enum), `last_updated`, and `is_active` (soft delete)
- Spatial data uses PostGIS SRID 4326 (WGS84)
- Coordinates are stored as decimal degrees plus PostGIS geometry columns
- Airport identifiers are cross-referenced via `airport_identifier_map` table (FAA ↔ ICAO ↔ IATA)
- Every data change writes to `change_history` with before/after values
- Map views (`v_map_airports_with_changes`, `v_active_tfrs_geojson`, `v_recent_obstacles`) return `ST_AsGeoJSON` for direct use by the frontend
- Route corridor functions (`fn_airports_in_route_corridor`, `fn_tfrs_on_route`) use `ST_DWithin` on geography casts for accurate nautical mile distance

## Dashboard Stack

- **Frontend:** React / Next.js with Google Maps JavaScript API (`@vis.gl/react-google-maps`)
- **Map clustering:** `@googlemaps/markerclusterer` for airport marker clustering at zoom-out
- **Backend API:** Next.js API routes or standalone Node.js REST API reading from PostgreSQL
- **Requires:** Google Maps API key (Maps JavaScript API enabled) stored as `GOOGLE_MAPS_API_KEY` env var
- **FAA API key:** Required for NOTAM and Airport Status agents — register at `https://api.faa.gov/s/`
