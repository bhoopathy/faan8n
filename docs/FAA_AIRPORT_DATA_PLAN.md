# FAA Airport Data Daily Change Tracking — Master Plan
## Pilot-Focused Cockpit Information System

**Version:** 1.0
**Last Updated:** 2026-02-02
**Purpose:** Track daily changes to all US airport data from FAA sources, structure it for pilot consumption, and deliver actionable notes to the cockpit.

---

## TABLE OF CONTENTS

1. [Project Overview](#1-project-overview)
2. [Pilot-Focused Data Requirements](#2-pilot-focused-data-requirements)
3. [FAA Data Sources — Complete Inventory](#3-faa-data-sources--complete-inventory)
4. [Database Schema Design](#4-database-schema-design)
5. [Data Structuring Strategy](#5-data-structuring-strategy)
6. [n8n Agent Implementation Plan](#6-n8n-agent-implementation-plan)
7. [Cockpit Note Generation & Delivery](#7-cockpit-note-generation--delivery)
8. [Conflict Detection & Resolution](#8-conflict-detection--resolution)
9. [Implementation Phases & Timeline](#9-implementation-phases--timeline)

---

## 1. PROJECT OVERVIEW

### Goal
Build an automated system that:
- Ingests daily airport data changes from all FAA sources
- Structures and stores data in a local PostgreSQL+PostGIS database
- Detects conflicts and incompatibilities across sources
- Generates pilot-friendly notes summarizing changes
- Delivers formatted briefs to the cockpit (EFB/tablet/dispatch)

### Architecture Overview

```
┌──────────────────────────────────────────────────────────────────┐
│                     n8n AUTOMATION LAYER                          │
│                                                                    │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌────────────┐ │
│  │  NASR Agent │  │  NFDD Agent│  │  DOF Agent │  │ NOTAM Agent│ │
│  │  (28-day)   │  │  (daily)   │  │  (daily)   │  │ (real-time)│ │
│  └──────┬─────┘  └──────┬─────┘  └──────┬─────┘  └──────┬─────┘ │
│         │               │               │               │        │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌────────────┐ │
│  │ CIFP Agent │  │  d-TPP     │  │Airport Stat│  │  TFR Agent │ │
│  │  (28-day)  │  │  Agent     │  │  API Agent │  │ (real-time)│ │
│  └──────┬─────┘  └──────┬─────┘  └──────┬─────┘  └──────┬─────┘ │
│         │               │               │               │        │
│         └───────────────┼───────────────┼───────────────┘        │
│                         ▼               ▼                         │
│              ┌─────────────────────────────────┐                 │
│              │   n8n COMBINER / MERGER AGENT    │                 │
│              │   - Normalize all source data    │                 │
│              │   - Detect conflicts             │                 │
│              │   - Flag for manual review       │                 │
│              └───────────────┬─────────────────┘                 │
│                              │                                    │
└──────────────────────────────┼────────────────────────────────────┘
                               ▼
              ┌─────────────────────────────────┐
              │     PostgreSQL + PostGIS DB       │
              │   (Structured Airport Data)       │
              └───────────────┬─────────────────┘
                              │
                              ▼
              ┌─────────────────────────────────┐
              │   COCKPIT NOTE GENERATOR         │
              │   - Pilot-readable briefs        │
              │   - Route-specific filtering     │
              │   - Priority/severity tagging    │
              └───────────────┬─────────────────┘
                              │
                              ▼
              ┌─────────────────────────────────┐
              │   DELIVERY CHANNELS              │
              │   - EFB (Electronic Flight Bag)  │
              │   - ACARS / Datalink             │
              │   - Dispatch Release             │
              │   - API for 3rd party EFB apps   │
              └─────────────────────────────────┘
```

---

## 2. PILOT-FOCUSED DATA REQUIREMENTS

### What Pilots Need to Know (Categorized by Operational Impact)

#### CATEGORY A — CRITICAL (Must-Know Before Departure)
| Data Point | Source | Impact |
|-----------|--------|--------|
| Runway closures | NOTAMs, NFDD | Cannot land/depart on closed runway |
| Airport closures | NOTAMs, NFDD | Divert required |
| ILS/LOC/GS outages | NOTAMs | Approach capability reduced |
| Runway length changes | NFDD, NASR | Performance calculations affected |
| Runway surface condition | NOTAMs | Braking action, contamination |
| TFRs along route or at destination | TFR/NOTAMs | Route deviation or hold required |
| Minimum altitude changes | CIFP, d-TPP | Terrain clearance |
| New obstacles near airport | Daily DOF | Departure/approach obstacle clearance |

#### CATEGORY B — IMPORTANT (Affects Flight Planning)
| Data Point | Source | Impact |
|-----------|--------|--------|
| Frequency changes (Tower, Ground, ATIS, CTAF) | NFDD, NASR | Communication setup |
| Taxiway closures or changes | NOTAMs | Ground movement planning |
| NAVAID frequency/status changes | NFDD, NASR | Navigation planning, backup |
| SID/STAR amendments | CIFP, d-TPP | FMS programming, fuel planning |
| New/amended instrument approaches | d-TPP, CIFP | Approach briefing changes |
| Airspace reclassification | NFDD, NASR | Communication/transponder requirements |
| ASOS/AWOS changes | NASR | Weather information availability |

#### CATEGORY C — INFORMATIONAL (Good to Know)
| Data Point | Source | Impact |
|-----------|--------|--------|
| Airport services changes (fuel, FBO) | NASR, Chart Supplement | Fuel planning, ground services |
| Airport lighting changes | NASR, NOTAMs | Night operations awareness |
| Contact information updates | Chart Supplement | Operational coordination |
| Based aircraft / traffic pattern changes | NASR | Situational awareness |
| Airport ownership/management changes | NFDD | Administrative awareness |

### Pilot Note Format Requirements
- **Concise** — Pilots scan, they don't read paragraphs
- **Structured** — Category → Airport → Change → Effective Date
- **Prioritized** — Critical items first, color-coded severity
- **Route-Filtered** — Only show changes relevant to planned route
- **Time-Bounded** — Show effective dates clearly (when does it start/end?)
- **ICAO/IATA coded** — Use standard airport identifiers pilots expect

---

## 3. FAA DATA SOURCES — COMPLETE INVENTORY

> **Detailed Reference:** For full access details, API specs, sample data formats, field definitions, and authentication requirements for every source below, see **[`FAA_DATA_SOURCES_REFERENCE.md`](./FAA_DATA_SOURCES_REFERENCE.md)**

### 3.1 Tier 1 — Daily/Real-Time Sources (PRIMARY for daily tracking)

#### A. NFDD (National Flight Data Digest)
- **URL:** `https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/nfdd/`
- **Frequency:** Daily (weekdays only, excludes weekends & federal holidays)
- **Format:** Text publication
- **Content:** Official record of ALL changes between AIRAC cycles
  - Airport data changes (name, status, elevation, magnetic variation)
  - Runway changes (length, width, surface, lighting, markings)
  - Frequency changes (Tower, Ground, CTAF, ATIS, Approach, Departure)
  - NAVAID changes (VOR, NDB, ILS commissioning/decommissioning)
  - Airspace amendments
  - Procedure changes
  - Fix/waypoint additions or removals
- **Pilot Relevance:** HIGH — This is the single most important daily source
- **Archive:** Past 2 years available online

#### B. Daily DOF (Daily Digital Obstacle File)
- **URL:** `https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dailydof/`
- **Frequency:** Daily
- **Format:** .DAT (text) and CSV
- **Content:**
  - New obstacles (towers, cranes, buildings, wind turbines)
  - Modified obstacles (height changes, lighting changes)
  - Removed obstacles
  - OAS number, lat/lon, type, AGL height, AMSL height, lighting, marking
- **Coverage:** All 50 states + US-controlled airspace
- **Pilot Relevance:** HIGH — Affects ODP (Obstacle Departure Procedures) and approach minimums

#### C. NOTAMs (Notices to Air Missions)
- **URL:** `https://notams.aim.faa.gov/notamSearch/`
- **API:** FAA API Portal (`https://api.faa.gov/s/`)
- **Frequency:** Real-time
- **Format:** Text (traditional), XML, JSON (via API)
- **Content:**
  - Airport closures/restrictions
  - Runway closures (permanent, temporary, construction)
  - Taxiway closures
  - NAVAID outages (VOR, ILS, LOC, GS, DME)
  - Lighting outages (REIL, VASI, PAPI, approach lights)
  - Airspace restrictions
  - Temporary Flight Restrictions (TFRs)
  - Construction and crane activity
  - Unserviceable equipment
- **Pilot Relevance:** CRITICAL — Required pre-flight reading per FAR 91.103
- **Note:** FAA launched modernized NOTAM Management Service (NMS) Sept 2025

#### D. Airport Status API (ASWS)
- **URL:** `https://api.faa.gov/s/`
- **GitHub:** `https://github.com/Federal-Aviation-Administration/ASWS`
- **Frequency:** Real-time
- **Format:** JSON REST API
- **Content:** Ground delays, ground stops, airport closure status, delay reasons, average delay times
- **Coverage:** Major US airports
- **Pilot Relevance:** HIGH — Affects ETAs, fuel planning, alternate selection

#### E. SWIM SCDS (System Wide Information Management)
- **URL:** `https://www.faa.gov/air_traffic/technology/swim`
- **Frequency:** Real-time / Near real-time
- **Format:** XML via Solace JMS messaging
- **Content:** STDDS surface movement, ASDE-X surface detection, SMES OOOI events, TAIS terminal automation
- **Access:** Requires SWIM agreement via portal
- **Pilot Relevance:** MEDIUM — More relevant for dispatch/ops than direct cockpit use

### 3.2 Tier 2 — 28-Day AIRAC Cycle Sources (BASELINE data)

#### F. NASR Subscription (National Airspace System Resources)
- **URL:** `https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/NASR_Subscription/`
- **Frequency:** 28-day AIRAC cycle
- **Format:** AIXM 5.1 (XML), CSV, Legacy TXT, ESRI Shapefile
- **Content:**
  - **APT:** Facility ID, name, type, city, state, lat/lon, elevation, status, ownership, fuel, services
  - **RWY:** Length, width, surface type/condition, weight bearing, markings, lighting, visual glide slope
  - **RWY END:** Lat/lon, elevation, displaced threshold, TDZ elev, approach lights, REIL
  - **FRQ:** ATIS, CTAF, Tower, Ground, Clearance, Approach, Departure, UNICOM
  - **NAV:** VOR, VORTAC, VOR/DME, TACAN, NDB, ILS components
  - **FIX:** Terminal and enroute fixes/waypoints
  - **ATS:** Victor airways, Jet routes, RNAV routes
  - **ARB:** Class B, C, D airspace boundaries
  - **WXL:** ASOS, AWOS stations with frequency and phone
- **Pilot Relevance:** CRITICAL — Complete reference dataset for all US airports
- **Online Browser:** eNASR at `https://enasr.faa.gov/`

#### G. CIFP (Coded Instrument Flight Procedures)
- **URL:** `https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/cifp/download/`
- **Frequency:** 28-day AIRAC cycle
- **Format:** ARINC 424 Version 18 (fixed-width text)
- **Content:** SIDs, STARs, Instrument Approach Procedures, missed approach, runway data, NAVAIDs, waypoints, airways, OROCA, Special Use Airspace
- **Pilot Relevance:** CRITICAL — Directly loaded into FMS

#### H. d-TPP (Digital Terminal Procedures Publication)
- **URL:** `https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dtpp/`
- **Frequency:** 28-day AIRAC cycle
- **Format:** PDF (individual plates) + XML metadata database
- **Content:** Approach charts, departure charts, STAR charts, airport diagrams, CVFP, MSA, takeoff minimums
- **Pilot Relevance:** CRITICAL — Actual charts pilots brief and fly
- **Change tracking:** XML "Compare Files" in "E" zip show what changed each cycle

#### I. Chart Supplement (formerly AFD)
- **URL:** `https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dafd/`
- **Frequency:** 56-day cycle
- **Format:** PDF (7 regional volumes) + XML database
- **Content:** Airport remarks, communication procedures, weather sources, services, TEC routes, preferred IFR routes

### 3.3 Tier 3 — Supplemental Sources

#### J. TFR (Temporary Flight Restrictions)
- **URL:** `https://tfr.faa.gov/tfr3/`
- **Frequency:** Real-time
- **Pilot Relevance:** CRITICAL — Violation = enforcement action or interception

#### K. FAA AIS Open Data (ArcGIS Portal)
- **URL:** `https://adds-faa.opendata.arcgis.com/`
- **Frequency:** 28-day cycle
- **Format:** Shapefile, GeoJSON, File Geodatabase, KML, CSV, REST API

#### L. NAS Status / ASPM
- **URL:** `https://nasstatus.faa.gov/` and `https://aspm.faa.gov/`
- **Frequency:** Real-time / Daily

---

## 4. DATABASE SCHEMA DESIGN

### Design Principles
- **Pilot-centric:** Every table maps to something a pilot cares about
- **Temporal:** All records track effective_date and expiration_date
- **Source-aware:** Every record tracks which FAA source it came from
- **Conflict-trackable:** Schema supports flagging conflicting data from different sources
- **Auditable:** Full change history with before/after values
- **Spatial:** PostGIS geometry for lat/lon, airspace boundaries, obstacle positions

See separate file: **`database/DATABASE_SCHEMA.sql`** for complete DDL.

### Entity Relationship Summary

```
airports (1) ──────< (many) runways
airports (1) ──────< (many) runway_ends (via runways)
airports (1) ──────< (many) frequencies
airports (1) ──────< (many) airport_remarks
airports (1) ──────< (many) airport_services
airports (1) ──────< (many) weather_stations
airports (1) ──────< (many) procedures (SID/STAR/IAP)
airports (1) ──────< (many) notams
airports (1) ──────< (many) airport_status_events
airports (1) ──────< (many) obstacles (via spatial proximity)
airports (1) ──────< (many) pilot_notes (generated output)

navaids (standalone, linked to airports optionally)
airspace_boundaries (standalone, linked to airports optionally)
tfrs (standalone, spatial)

nfdd_daily_changes ──> references any entity by type + ID
data_conflicts ──> references any two conflicting records
change_history ──> audit trail for any entity
data_sync_log ──> tracks all ingestion runs
pilot_notes (1) ──────< (many) pilot_note_items
```

---

## 5. DATA STRUCTURING STRATEGY

### 5.1 Normalization Rules

#### Airport Identifiers
| Source Format | Normalized To | Example |
|--------------|---------------|---------|
| FAA Location ID (3-4 char) | `faa_id` | `LAX` |
| ICAO Code (4 char) | `icao_code` | `KLAX` |
| IATA Code (3 char) | `iata_code` | `LAX` |
| FAA Site Number | `faa_site_number` | `01818.*A` |

#### Coordinates
| Source | Normalized To |
|--------|---------------|
| NASR (DMS: `33-56-33.0120N`) | Decimal degrees + PostGIS POINT (SRID 4326) |
| DOF (DMS) | Decimal degrees + PostGIS POINT (SRID 4326) |
| ArcGIS (Decimal degrees) | PostGIS POINT (SRID 4326) |

#### Frequencies
- All stored as decimal MHz with 3 decimal places (e.g., `118.250`)

#### Altitudes/Elevations
- MSL in feet → `elevation_msl_ft` (integer)
- AGL in feet → `height_agl_ft` (integer)

#### Runway Dimensions
- Length/width in integer feet
- Surface: Enum `ASPH`, `CONC`, `TURF`, `GRVL`, `DIRT`, `WATER`, `OTHER`
- Condition: Enum `GOOD`, `FAIR`, `POOR`, `CLOSED`

### 5.2 Source Priority Matrix

When the same data point comes from multiple sources:

| Data Type | Priority 1 (Authoritative) | Priority 2 | Priority 3 |
|-----------|---------------------------|------------|------------|
| Airport status | NOTAM | NFDD | NASR |
| Runway physical data | NFDD | NASR | AIS Open Data |
| Runway operational status | NOTAM | NFDD | Airport Status API |
| Frequencies | NFDD | NASR | Chart Supplement |
| NAVAID status | NOTAM | NFDD | NASR |
| Procedures (SID/STAR/IAP) | CIFP | d-TPP metadata | NFDD |
| Obstacles | Daily DOF | DOF (56-day) | NASR |
| Airspace | NFDD | NASR | AIS Open Data |
| Airport services | Chart Supplement | NASR | — |
| Delays/Ground stops | Airport Status API | NAS Status | NOTAMs |
| TFRs | TFR feed/NOTAM | — | — |

### 5.3 Data Categorization Tags for Pilots

Every stored record gets tagged with:

```
OPERATIONAL_IMPACT:
  - CRITICAL    → Cannot use airport/runway/navaid; must divert or change plan
  - SIGNIFICANT → Approach/departure capability reduced
  - MODERATE    → Planning adjustment required
  - MINOR       → Awareness only

CHANGE_TYPE:
  - CLOSURE     → Closed/decommissioned
  - NEW         → New entity added
  - AMENDED     → Changed value
  - TEMPORARY   → Time-limited (NOTAM-driven)
  - PERMANENT   → Persists beyond current AIRAC cycle

FLIGHT_PHASE:
  - PREFLIGHT   → Affects planning (fuel, route, alternate)
  - DEPARTURE   → Affects takeoff/SID
  - ENROUTE     → Affects cruise (airway, NAVAID, airspace, TFR)
  - ARRIVAL     → Affects STAR/approach
  - GROUND_OPS  → Affects taxi/parking
```

---

## 6. n8n AGENT IMPLEMENTATION PLAN

### 6.1 Agent Summary

| Agent | Schedule | Source | Action |
|-------|----------|--------|--------|
| NFDD Daily | Daily 0600 UTC | NFDD webpage | Parse text → staging |
| Daily DOF | Daily 0630 UTC | DOF download | Parse CSV → staging |
| NOTAM Poller | Every 15 min | FAA NOTAM API | JSON → notams table |
| Airport Status | Every 15 min | ASWS REST API | JSON → status table |
| NASR Refresh | AIRAC date | NASR ZIP download | Full baseline refresh |
| CIFP Refresh | AIRAC date | CIFP ZIP download | Procedure refresh |
| d-TPP Refresh | AIRAC date | d-TPP ZIP download | Chart metadata refresh |
| Master Combiner | Daily 0700 UTC | All staging tables | Normalize + merge + conflict detect |
| Conflict Notifier | After combiner | Conflicts table | Alert admin team |
| Note Generator | After combiner | Change history | Generate pilot notes |

### 6.2 Agent Detail: NFDD Daily
```
Workflow: FAA_NFDD_Daily
Schedule: Daily at 06:00 UTC
Steps:
  1. HTTP Request → GET NFDD page for today's date
  2. Text Parser → Extract change entries
  3. For each entry extract:
     - change_type, entity_type, facility_id
     - field changed, old_value, new_value, effective_date
  4. Postgres → INSERT INTO staging_nfdd_changes
  5. Error Handler → Log failures, retry once
```

### 6.3 Agent Detail: Daily DOF
```
Workflow: FAA_DailyDOF
Schedule: Daily at 06:30 UTC
Steps:
  1. HTTP Request → Download Daily DOF file
  2. CSV Parser → Parse obstacle records
  3. Diff vs existing → Identify NEW, MODIFIED, REMOVED
  4. Postgres → INSERT INTO staging_obstacle_changes
```

### 6.4 Agent Detail: NOTAM Poller
```
Workflow: FAA_NOTAM_Poller
Schedule: Every 15 minutes
Steps:
  1. HTTP Request → FAA NOTAM API
  2. JSON Parser → Extract NOTAM fields
  3. Dedup Check → Skip if already stored
  4. Categorizer → Assign impact, change_type, flight_phase
  5. Postgres → UPSERT INTO notams
  6. Expiry Check → Mark expired NOTAMs inactive
```

### 6.5 Agent Detail: Master Combiner
```
Workflow: FAA_MasterCombiner
Schedule: Daily 0700 UTC (after daily agents)
Steps:
  1. Read all staging tables for today
  2. Normalize identifiers (FAA↔ICAO↔IATA)
  3. Normalize coordinates to decimal degrees
  4. Cross-reference changes against baseline
  5. RUN CONFLICT DETECTION (Section 8)
  6. Write to production tables
  7. Write to change_history
  8. Flag conflicts → data_conflicts table
  9. Generate pilot notes
  10. Trigger delivery pipeline
```

### 6.6 Error Handling Strategy
- HTTP failure: 3 retries with exponential backoff
- Parse failure: Log raw data, skip record, continue
- DB write failure: Rollback transaction, alert admin
- Conflict detected: Write to data_conflicts, do NOT write to production
- Failed records → staging_errors table (dead letter queue)
- Daily health check verifies all agents ran successfully

---

## 7. COCKPIT NOTE GENERATION & DELIVERY

### 7.1 Sample Pilot Note Format

```
┌─────────────────────────────────────────────────────┐
│  AIRPORT CHANGE BRIEF — 2026-02-02                  │
│  Generated: 0700 UTC | AIRAC: 2601 (Eff 2026-01-23)│
├─────────────────────────────────────────────────────┤
│                                                       │
│  ★★★ CRITICAL ★★★                                    │
│                                                       │
│  KLAX — Los Angeles Intl                             │
│  [CLOSURE] RWY 24R CLOSED until 2026-02-15           │
│  Source: NOTAM 02/123  Eff: 2026-01-28               │
│  Impact: Arrivals from west expect RWY 24L/25L       │
│                                                       │
│  KSFO — San Francisco Intl                           │
│  [NAVAID] ILS RWY 28R LOC UNUSABLE                   │
│  Source: NOTAM 02/456  Eff: 2026-02-01               │
│  Impact: ILS 28R NA, use RNAV (GPS) or ILS 28L      │
│                                                       │
│  ★★ IMPORTANT ★★                                     │
│                                                       │
│  KDEN — Denver Intl                                  │
│  [FREQUENCY] TWR changed 132.350 → 132.575          │
│  Source: NFDD 2026-02-01  Eff: 2026-02-01            │
│  Impact: Update comm preset for Denver Tower          │
│                                                       │
│  ★ INFORMATIONAL ★                                   │
│                                                       │
│  KPHX — Phoenix Sky Harbor                           │
│  [OBSTACLE] New crane 285ft AGL 1.2nm NE of RWY 25L │
│  Source: Daily DOF 2026-02-01                        │
│  Impact: Above ODP slope — verify departure proc     │
│                                                       │
│  ⚠⚠ CONFLICT ALERTS (DATA UNDER REVIEW) ⚠⚠          │
│                                                       │
│  KJFK — RWY 13R length: NFDD says 14511ft,          │
│  NASR says 14572ft. UNDER MANUAL REVIEW.             │
│  Do NOT rely on either value until resolved.          │
│                                                       │
├─────────────────────────────────────────────────────┤
│  ROUTE FILTER (KLAX→KJFK, Alt: KEWR):              │
│  DEP: KLAX RWY 24R closure                           │
│  ENR: No new TFRs on route                           │
│  ARR: KJFK RWY 13R data conflict — verify            │
│  ALT: KEWR — No active changes                       │
└─────────────────────────────────────────────────────┘
```

### 7.2 Delivery Channels (Phase 1)

| Channel | Format | Method | Audience |
|---------|--------|--------|----------|
| EFB API | JSON | REST API endpoint | Pilots (iPad/tablet EFB apps) |
| Web Dashboard | HTML | Browser-based dashboard | Ops control, pilot briefing room, data admins |

> **Future channels (not in initial scope):** ACARS/Datalink, Dispatch Release PDF, Email/Push notifications. These can be added later once EFB API and Dashboard are stable.

### 7.3 Web Dashboard — Google Maps Integration

#### Tech Stack
| Component | Technology |
|-----------|-----------|
| Frontend Framework | React / Next.js |
| Map Library | Google Maps JavaScript API via `@vis.gl/react-google-maps` |
| Map Data Overlay | `@googlemaps/markerclusterer` for airport clustering at zoom-out |
| Backend API | Node.js REST API (or Next.js API routes) serving from PostgreSQL |
| Spatial Queries | PostGIS `ST_DWithin`, `ST_MakeLine`, `ST_Buffer` for route corridors |

#### Google Maps API Key
- Register at: https://console.cloud.google.com/google/maps-apis
- Required APIs to enable:
  - Maps JavaScript API
  - Geocoding API (optional — airports already have coordinates)
- Store key in environment variable: `GOOGLE_MAPS_API_KEY`
- Restrict key to your dashboard domain in Google Cloud Console

#### Dashboard Layout

```
┌──────────────────────────────────────────────────────────────┐
│  FAA Airport Change Tracker                    [2026-02-02]  │
│  AIRAC: 2601 | Changes Today: 47 | Conflicts: 3             │
├───────────────────────────────┬──────────────────────────────┤
│                               │                              │
│   ┌───────────────────────┐   │  CHANGE DETAILS PANEL        │
│   │                       │   │                              │
│   │    GOOGLE MAP          │   │  ┌─ KLAX ──────────────┐   │
│   │                       │   │  │ ★ CRITICAL (1)       │   │
│   │   [airport markers     │   │  │ RWY 24R CLOSED       │   │
│   │    color-coded by      │   │  │ until 2026-02-15     │   │
│   │    severity]           │   │  │ Source: NOTAM 02/123 │   │
│   │                       │   │  ├─────────────────────┤   │
│   │   ★ = CRITICAL        │   │  │ ★★ IMPORTANT (2)     │   │
│   │   ◆ = IMPORTANT       │   │  │ TWR freq → 132.575   │   │
│   │   ● = INFORMATIONAL   │   │  │ New RNAV approach    │   │
│   │   ⚠ = CONFLICT        │   │  ├─────────────────────┤   │
│   │                       │   │  │ ⚠ CONFLICTS (1)      │   │
│   │   [route line drawn    │   │  │ RWY 06R length       │   │
│   │    when route entered] │   │  │ mismatch — REVIEW    │   │
│   │                       │   │  └──────────────────────┘   │
│   └───────────────────────┘   │                              │
│                               │  [Resolve Conflict]          │
│   ROUTE INPUT:                │  [View Full History]         │
│   DEP: [KLAX] → ARR: [KJFK]  │  [Export Note]               │
│   ALT: [KEWR]  [Filter Map]  │                              │
│                               │                              │
├───────────────────────────────┴──────────────────────────────┤
│  FILTER BAR:                                                  │
│  [All] [CRITICAL] [IMPORTANT] [INFO] [CONFLICTS]             │
│  Source: [All ▼]  Date: [Today ▼]  State: [All ▼]           │
└──────────────────────────────────────────────────────────────┘
```

#### Map Features

**1. Airport Markers (Color-Coded by Highest Severity)**

| Marker | Condition | Color |
|--------|-----------|-------|
| ★ | Has CRITICAL change or active conflict blocking notes | Red |
| ◆ | Has IMPORTANT change (no critical) | Orange |
| ● | Has INFORMATIONAL change only | Blue |
| ○ | No active changes | Gray (hidden by default) |
| ⚠ | Has unresolved conflict | Yellow pulsing ring overlay |

Markers use `google.maps.marker.AdvancedMarkerElement` with custom HTML for severity-coded pins. At zoom levels showing 50+ airports, markers cluster using `@googlemaps/markerclusterer` with cluster color reflecting the highest severity in the group.

**2. Click Airport → Change Detail Panel**

When a user clicks an airport marker:
```
API Call: GET /api/airports/{icao}/changes?date=today
Response: {
  airport: { icao: "KLAX", name: "Los Angeles Intl", lat, lon },
  changes: [
    {
      severity: "CRITICAL",
      tag: "CLOSURE",
      headline: "RWY 24R CLOSED until 2026-02-15",
      source: "NOTAM 02/123",
      effective_date: "2026-01-28",
      flight_phase: "ARRIVAL",
      detail: "...",
      pilot_action: "Expect RWY 24L/25L for arrivals from west"
    },
    ...
  ],
  conflicts: [
    {
      type: "VALUE_MISMATCH",
      severity: "HIGH",
      field: "RWY 06R length",
      source_a: { source: "NFDD", value: "10300" },
      source_b: { source: "NASR", value: "10285" },
      status: "OPEN"
    }
  ],
  active_notams: [ ... ],
  summary: { critical: 1, important: 2, info: 3, conflicts: 1 }
}
```

**3. Route Corridor Filtering**

When a user enters a route (DEP → ARR with optional alternates):

```
Step 1: User enters ICAO codes
        DEP: KLAX  ARR: KJFK  ALT: KEWR

Step 2: Frontend sends to API
        POST /api/routes/filter
        Body: { departure: "KLAX", arrival: "KJFK", alternates: ["KEWR"] }

Step 3: Backend builds route corridor using PostGIS
        -- Create great circle line between airports
        SELECT ST_MakeLine(
          (SELECT geom FROM airports WHERE icao_code = 'KLAX'),
          (SELECT geom FROM airports WHERE icao_code = 'KJFK')
        ) AS route_line;

        -- Buffer line to create corridor (100nm ≈ 1.85 degrees rough)
        -- Use ST_Buffer with geography cast for accurate nm distance
        SELECT ST_Buffer(route_line::geography, 185200)::geometry
        AS corridor;  -- 185200 meters ≈ 100nm

        -- Find all airports with changes inside corridor
        SELECT a.* FROM airports a
        JOIN change_history ch ON ch.entity_id = a.id
        WHERE ST_Within(a.geom, corridor)
          AND ch.recorded_at::date = CURRENT_DATE;

Step 4: Map draws:
        - Route line (blue dashed) from DEP to ARR
        - Corridor shading (light blue translucent polygon)
        - Only markers inside corridor are shown
        - DEP/ARR/ALT airports highlighted with special markers

Step 5: Detail panel shows route-filtered changes:
        DEP: KLAX — 1 CRITICAL (RWY closure)
        ENR: No TFRs on route, 2 INFO changes at enroute airports
        ARR: KJFK — 1 CONFLICT (RWY length mismatch)
        ALT: KEWR — No active changes ✓
```

**4. Additional Map Layers (Toggle On/Off)**

| Layer | Source | Display |
|-------|--------|---------|
| TFR Boundaries | tfrs table (PostGIS polygons) | Red shaded polygons with TFR type label |
| New Obstacles | obstacles table (today's DOF additions) | Orange triangle markers with height label |
| NAVAID Outages | notams WHERE entity_affected = 'NAV' | X marker on affected NAVAID position |
| Airspace Changes | change_history WHERE entity_type = 'AIRSPACE' | Highlighted airspace boundary segments |

**5. Map Interaction Summary**

| Action | Result |
|--------|--------|
| Click airport marker | Opens change detail panel for that ICAO |
| Enter route (DEP/ARR/ALT) | Draws corridor, filters map to route-relevant airports |
| Toggle severity filter | Show/hide markers by CRITICAL/IMPORTANT/INFO |
| Toggle conflict filter | Show only airports with unresolved conflicts |
| Toggle TFR layer | Show/hide TFR boundary polygons |
| Toggle obstacles layer | Show/hide new obstacle markers |
| Click conflict in panel | Opens conflict resolution view with side-by-side comparison |
| Zoom in/out | Markers cluster/uncluster automatically |

#### Dashboard API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/airports/with-changes` | GET | All airports with active changes (for map markers) |
| `/api/airports/{icao}/changes` | GET | Full change details for one airport |
| `/api/routes/filter` | POST | Route corridor filtering (returns airports + changes in corridor) |
| `/api/conflicts/open` | GET | All open conflicts (for conflict dashboard view) |
| `/api/conflicts/{id}/resolve` | POST | Submit conflict resolution |
| `/api/pilot-notes/today` | GET | Today's generated pilot notes |
| `/api/pilot-notes/route` | POST | Route-specific pilot note generation |
| `/api/tfrs/active` | GET | Active TFRs with GeoJSON boundaries |
| `/api/obstacles/recent` | GET | Recently added/modified obstacles |
| `/api/sync/health` | GET | Data sync status for all sources |

### 7.4 Route-Specific Filtering Logic
```
Input: Route KLAX → KJFK (alternate KEWR)
Filters:
  1. Departure airport: KLAX
  2. Destination airport: KJFK
  3. Alternate airports: KEWR (if specified)
  4. Enroute airports: Within 100nm of route centerline (PostGIS corridor)
  5. Enroute navaids: All referenced in filed route
  6. TFRs: Any polygon intersecting route corridor (ST_Intersects)
  7. Airspace: Any changes along route
```

---

## 8. CONFLICT DETECTION & RESOLUTION

### 8.1 Why Conflicts Occur
- Sources update at different frequencies (NFDD daily vs NASR 28-day)
- Real-time NOTAMs may conflict with published NFDD changes
- Data entry errors at FAA
- Timing gaps between publication and baseline update
- AIRAC cycle boundary issues (old cycle vs new cycle data)

### 8.2 Conflict Types

#### ⚠ TYPE 1: VALUE MISMATCH (Most Common)
```
Same field, different values from different sources.
Example: NFDD says RWY 13R = 14511ft, NASR says 14572ft.
Detection: Compare NFDD new_value against NASR baseline.
```

#### ⚠ TYPE 2: TEMPORAL OVERLAP
```
Two NOTAMs cover overlapping times with contradictory status.
Example: NOTAM A says RWY closed 0800-1600, NOTAM B says available 24/7.
Detection: Check overlapping time ranges for same facility+entity.
```

#### ⚠ TYPE 3: SOURCE DESYNCHRONIZATION
```
AIRAC boundary causes old/new cycle data to coexist.
Example: NOTAM references OLD ILS frequency, NASR shows NEW.
Detection: Within 3 days of AIRAC date, cross-check NOTAMs vs new baseline.
```

#### ⚠ TYPE 4: PROCEDURE vs OBSTACLE CONFLICT
```
New obstacle may penetrate procedure clearance surface.
Example: New 350ft crane where ODP assumed max 280ft obstacle.
Detection: For each new obstacle, check departure procedures at nearby airports.
```

#### ⚠ TYPE 5: FREQUENCY COLLISION
```
Same frequency assigned to two services at nearby airports.
Example: Airport A tower changed to 125.500, Airport B (15nm away) uses same.
Detection: Search airports within 30nm for same frequency on similar service.
```

#### ⚠ TYPE 6: IDENTIFIER MISMATCH
```
Identifier mapping fails between sources.
Example: NFDD says "DCA" but NOTAM uses "KDCA" and mapping table fails.
Detection: Flag any record where identifier cannot be resolved.
```

### 8.3 Conflict Severity Levels

| Severity | Criteria | Action |
|----------|----------|--------|
| **CRITICAL** | Affects runway usability, approach minimums, obstacle clearance | Block from pilot notes, immediate manual review, alert dispatch |
| **HIGH** | Affects frequencies, navaid status, procedure details | Include with ⚠ warning, manual review within 4 hours |
| **MEDIUM** | Affects services, lighting, non-critical data | Include with note, review within 24 hours |
| **LOW** | Administrative data, identifier mapping | Log for batch review |

### 8.4 Manual Resolution Workflow

```
1. Conflict detected → data_conflicts table (status = 'OPEN')

2. Conflict Notifier Agent sends alert:
   - Email to data admin with conflict details
   - Dashboard notification with affected airports and severity

3. Data Admin reviews in Conflict Dashboard:
   - Side-by-side value comparison
   - Links to source documents (NFDD text, NOTAM, NASR record)
   - Resolution options:
     a) Accept Source A → Update production, mark resolved
     b) Accept Source B → Update production, mark resolved
     c) Enter corrected value → Update production, mark resolved
     d) Defer → Wait for next FAA update
     e) Escalate → Contact FAA AIS for clarification

4. Resolution recorded:
   - resolution_action, resolved_by, resolved_at, resolution_notes
   - change_history updated with correction

5. If CRITICAL/HIGH conflict resolved:
   - Updated pilot note generated immediately
   - Pushed to cockpit channels
   - Old conflicted note marked superseded
```

### 8.5 Conflict Dashboard Requirements
- List all OPEN conflicts sorted by severity
- Filter by: severity, type, airport, date range
- Side-by-side value comparison
- Direct links to FAA source documents
- One-click resolution buttons
- Audit trail of all resolutions
- Statistics: conflicts per day, resolution time, by type
- Alert when conflict count exceeds threshold

---

## 9. IMPLEMENTATION PHASES & TIMELINE

### Phase 1: Foundation (Week 1-2)
- [ ] Set up PostgreSQL + PostGIS database
- [ ] Create all schema tables (DATABASE_SCHEMA.sql)
- [ ] Create identifier mapping table (FAA ↔ ICAO ↔ IATA)
- [ ] Create n8n project with shared credentials

### Phase 2: Baseline Data Load (Week 2-3)
- [ ] Build NASR Agent — download and parse full subscription
- [ ] Load airports, runways, frequencies, navaids
- [ ] Verify integrity against eNASR browser
- [ ] Build CIFP Agent — parse ARINC 424 procedures
- [ ] Build d-TPP Agent — parse XML metadata

### Phase 3: Daily Change Tracking (Week 3-4)
- [ ] Build NFDD Daily Agent
- [ ] Build Daily DOF Agent
- [ ] Build Master Combiner Agent
- [ ] Build change_history audit trail
- [ ] Test: 5 days of data verification

### Phase 4: Real-Time Data (Week 4-5)
- [ ] Build NOTAM Polling Agent
- [ ] Build Airport Status Agent
- [ ] NOTAM deduplication and expiry logic
- [ ] Test: 1 week monitoring

### Phase 5: Conflict Detection (Week 5-6)
- [ ] Implement all 6 conflict types in Combiner
- [ ] Build Conflict Notifier Agent
- [ ] Build Conflict Resolution Dashboard
- [ ] Test: Synthetic conflicts

### Phase 6: Pilot Notes & Delivery (Week 6-8)
- [ ] Build Cockpit Note Generator Agent
- [ ] Build note formatting (JSON, text, HTML)
- [ ] Build route-specific filtering
- [ ] Build EFB API endpoint
- [ ] Build ACARS formatting (220 char limit)
- [ ] Pilot review of sample notes

### Phase 7: Hardening & Monitoring (Week 8-10)
- [ ] Error handling and retry logic
- [ ] Dead letter queue
- [ ] Daily health check agent
- [ ] Performance optimization (indexes, partitioning)
- [ ] Data retention policy
- [ ] Operations documentation

---

## APPENDIX A: 2026 AIRAC Cycle Dates

| Cycle | Effective Date |
|-------|---------------|
| 2601 | January 23 |
| 2602 | February 20 |
| 2603 | March 20 |
| 2604 | April 17 |
| 2605 | May 15 |
| 2606 | June 12 |
| 2607 | July 10 |
| 2608 | August 7 |
| 2609 | September 4 |
| 2610 | October 2 |
| 2611 | October 30 |
| 2612 | November 27 |
| 2613 | December 25 |

## APPENDIX B: Key FAA URLs

| Resource | URL |
|----------|-----|
| NASR Subscription | https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/NASR_Subscription/ |
| NFDD Archive | https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/nfdd/ |
| Daily DOF | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dailydof/ |
| NOTAM Search | https://notams.aim.faa.gov/notamSearch/ |
| FAA API Portal | https://api.faa.gov/s/ |
| CIFP Download | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/cifp/download/ |
| d-TPP Download | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dtpp/ |
| Chart Supplement | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dafd/ |
| eNASR Browser | https://enasr.faa.gov/ |
| SWIM Program | https://www.faa.gov/air_traffic/technology/swim |
| AIS Open Data | https://adds-faa.opendata.arcgis.com/ |
| ASWS GitHub | https://github.com/Federal-Aviation-Administration/ASWS |
| TFR Graphics | https://tfr.faa.gov/tfr3/ |
| NAS Status | https://nasstatus.faa.gov/ |

## APPENDIX C: Data Format Reference

| Source | Format | Parser Needed |
|--------|--------|---------------|
| NASR APT/RWY/FRQ | CSV (pipe-delimited) | CSV parser with field mapping |
| NASR AIXM | XML (AIXM 5.1 / GML) | XML parser with XPath |
| CIFP | ARINC 424-18 (fixed-width) | Custom fixed-width parser |
| d-TPP metadata | XML | Standard XML parser |
| NFDD | Text (semi-structured) | Regex-based parser |
| Daily DOF | .DAT / CSV | CSV parser |
| NOTAMs | Text / JSON (API) | JSON parser (API) |
| Airport Status API | JSON | Standard JSON parser |
| AIS Open Data | GeoJSON / Shapefile | GeoJSON parser / GDAL |
