# FAA Data Sources — Complete Reference
## Access Details, Formats, API Specs & Sample Data

**Version:** 1.0
**Last Updated:** 2026-02-02
**Purpose:** Single reference document for every FAA data source used in this system, including exact access methods, authentication, data formats, field specs, and sample data patterns.

---

## TABLE OF CONTENTS

1. [NFDD — National Flight Data Digest (Daily)](#1-nfdd--national-flight-data-digest)
2. [Daily DOF — Digital Obstacle File (Daily)](#2-daily-dof--digital-obstacle-file)
3. [NOTAMs — Notices to Air Missions (Real-Time)](#3-notams--notices-to-air-missions)
4. [Airport Status API — ASWS (Real-Time)](#4-airport-status-api--asws)
5. [NASR — National Airspace System Resources (28-Day)](#5-nasr--national-airspace-system-resources)
6. [CIFP — Coded Instrument Flight Procedures (28-Day)](#6-cifp--coded-instrument-flight-procedures)
7. [d-TPP — Digital Terminal Procedures (28-Day)](#7-d-tpp--digital-terminal-procedures)
8. [Chart Supplement / AFD (56-Day)](#8-chart-supplement--afd)
9. [TFR — Temporary Flight Restrictions (Real-Time)](#9-tfr--temporary-flight-restrictions)
10. [SWIM SCDS — System Wide Information Management (Real-Time)](#10-swim-scds--system-wide-information-management)
11. [FAA AIS Open Data — ArcGIS Portal (28-Day)](#11-faa-ais-open-data--arcgis-portal)
12. [NAS Status / ASPM (Real-Time / Daily)](#12-nas-status--aspm)
13. [FAA 5010 Airport Master Record](#13-faa-5010-airport-master-record)
14. [Digital Charts — VFR/IFR (56-Day)](#14-digital-charts--vfrifr)
15. [ADDS — Aviation Weather (Real-Time)](#15-adds--aviation-weather)

---

## 1. NFDD — National Flight Data Digest

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | National Flight Data Digest |
| **Publisher** | FAA Aeronautical Information Services (AIS) |
| **Update Frequency** | Daily (weekdays only — no weekends or federal holidays) |
| **Data Type** | Incremental changes to aeronautical data between AIRAC cycles |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/nfdd/ |
| **Method** | HTTP GET (web page with links to daily digest files) |
| **Authentication** | None required |
| **Archive Retention** | Past 2 years available online |
| **Typical publish time** | ~0500 UTC (previous business day's changes) |

### Data Format
- **Format:** Semi-structured text (human-readable publication)
- **Encoding:** ASCII / UTF-8
- **Parser needed:** Regex-based text parser

### Content Fields
Each NFDD entry typically contains:
```
- Entry number / sequence
- Effective date of change
- State
- City
- Facility name and FAA ID
- Entity type (AIRPORT, RUNWAY, NAVAID, FREQUENCY, etc.)
- Field changed (e.g., "RWY 09/27 LENGTH", "TWR FREQ")
- Old value
- New value
- Remarks
```

### Sample NFDD Entry
```
DAILY FLIGHT INFORMATION DIGEST
DATE: 02/01/2026

1. EFFECTIVE 02/01/2026
   CALIFORNIA
   LOS ANGELES
   LOS ANGELES INTL (LAX)
   RWY 06R/24L LENGTH CHANGED FROM 10285 TO 10300

2. EFFECTIVE 02/01/2026
   COLORADO
   DENVER
   DENVER INTL (DEN)
   ATCT FREQ CHANGED FROM 132.350 TO 132.575

3. EFFECTIVE 02/20/2026 (NEXT AIRAC CYCLE)
   NEW YORK
   NEW YORK
   JOHN F KENNEDY INTL (JFK)
   VOR/DME JFK FREQ CHANGED FROM 115.900 TO 115.950
```

### What This Source Provides to Pilots
- Official daily record of ALL aeronautical changes (most authoritative daily source)
- Runway length/width/surface changes → Performance calculations
- Frequency changes → Comm preset updates
- NAVAID commissioning/decommissioning → Navigation planning
- Airspace amendments → Clearance/transponder requirements
- New fix/waypoint additions → Route planning

### Known Limitations
- Text format requires custom parser (not machine-friendly)
- Not published on weekends/holidays (changes accumulate)
- Some entries reference future effective dates (pre-published)
- No API — must scrape web page

---

## 2. Daily DOF — Digital Obstacle File

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Daily Digital Obstacle File |
| **Publisher** | FAA Aeronautical Information Services (AIS) |
| **Update Frequency** | Daily |
| **Data Type** | All known obstacles of interest to aviation in the US |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dailydof/ |
| **Method** | HTTP GET (download .DAT or CSV file) |
| **Authentication** | None required |
| **Also available via** | FAA AIS Open Data ArcGIS Hub |

### Data Format
- **Primary format:** Fixed-width .DAT file (also viewable as text)
- **Secondary format:** CSV (for GIS import)
- **Encoding:** ASCII
- **Parser needed:** Fixed-width text parser or CSV parser

### Field Specification (DAT format)
```
Column   Width  Field
1-2      2      ORS Code (Obstacle Repository System)
3-8      6      Obstacle Number
9-10     2      Verification Status
11-12    2      Country Code
13-14    2      State Code
15-34    20     City Name
35-48    14     Latitude (DMS: DD-MM-SS.SSSS[N/S])
49-62    14     Longitude (DMS: DDD-MM-SS.SSSS[E/W])
63-67    5      Obstacle Type
68-72    5      Quantity
73-77    5      AGL Height (feet)
78-82    5      AMSL Height (feet)
83-83    1      Lighting Code
84-84    1      Horizontal Accuracy
85-85    1      Vertical Accuracy
86-86    1      Mark Indicator
87-93    7      FAA Study Number
94-99    6      Action (ADD/CHG/DEL)
100-107  8      Julian Date of Action
```

### Sample Data
```
1 123456VE US CA LOS ANGELES     33-56-33.0120N 118-24-28.8000W TOWER 00001 00350 00442 D 1 1 P ASN1234 ADD 2026032
1 234567VE US NY NEW YORK        40-38-23.0000N 073-46-44.0000W CRANE 00001 00285 00298 R 2 2 N BSN5678 CHG 2026032
```

### What This Source Provides to Pilots
- New obstacles → Obstacle Departure Procedure (ODP) impact
- Height changes → May affect approach/departure minimums
- Obstacle removal → May lower required climb gradients
- Crane activity → Temporary construction near airports
- Lighting changes → Night operation awareness

### Known Limitations
- Full file (not incremental) — must diff against previous day
- Fixed-width format is error-prone to parse
- Coordinate format is DMS, requires conversion to decimal degrees
- Some obstacles are unverified (check Verification Status field)

---

## 3. NOTAMs — Notices to Air Missions

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Notices to Air Missions (formerly Notices to Airmen) |
| **Publisher** | FAA / US NOTAM Office |
| **Update Frequency** | Real-time (continuous) |
| **Data Type** | Operational status changes, closures, restrictions |
| **Cost** | Free / Public |

### Access
| Field | Value |
|-------|-------|
| **Web Search** | https://notams.aim.faa.gov/notamSearch/ |
| **Digital NOTAM** | https://notams.aim.faa.gov/dnotam/ |
| **API Portal** | https://api.faa.gov/s/ (requires API key) |
| **SWIM Feed** | Via SWIM SCDS (requires SWIM agreement) |
| **NASA API** | https://dip.amesaero.nasa.gov (redistributes FAA NOTAMs with JSON) |
| **Authentication** | API key required for FAA API; SWIM agreement for SWIM feed |
| **Modernization** | FAA NOTAM Management Service (NMS) launched Sept 2025, transitioning to single-source by late Spring 2026 |

### API Details (FAA API Portal)
```
Base URL: https://api.faa.gov/
Auth: API key in header (X-API-Key) or query param
Endpoint: /notam/v1/notams (verify current path on portal)
Method: GET
Response: JSON

Query Parameters:
  - locationId: Airport identifier (e.g., "KLAX")
  - type: NOTAM type filter
  - effectiveStartDate: ISO 8601 date
  - effectiveEndDate: ISO 8601 date
  - pageSize: Results per page
  - pageNum: Page number

Rate Limits: Varies by API tier (check portal)
```

### NOTAM Format (Traditional)
```
!LAX 02/123 LAX RWY 06R/24L CLSD 2602010800-2602151600

Decoded:
  !LAX           → Affected facility
  02/123         → NOTAM number (month/sequence)
  LAX            → Location
  RWY 06R/24L    → Entity affected
  CLSD           → Condition (CLOSED)
  2602010800     → Effective start (YYMMDDHHmm UTC)
  2602151600     → Effective end (YYMMDDHHmm UTC)
```

### NOTAM Classification Types
| Type | Description | Pilot Impact |
|------|------------|--------------|
| **NOTAM-D** | Distant — distributed beyond local area | Wide distribution, important changes |
| **FDC NOTAM** | Flight Data Center — regulatory in nature | Procedure/airspace changes, TFRs |
| **Pointer NOTAM** | Points to another NOTAM | Follow reference to primary NOTAM |
| **SAA NOTAM** | Special Activity Airspace | Military airspace activation |
| **GPS NOTAM** | GPS interference/outage | RNAV/GPS approach availability |

### Common NOTAM Keywords for Parsing
```
CLSD / CLOSED     → Closure
U/S               → Unserviceable
NOT STD           → Not standard
LGT OUT / LGTS    → Lighting out
RWY, TWY, APRON   → Specific area
ILS, VOR, NDB     → Navaid type
NA / NOT AVBL     → Not available
TFR               → Temporary Flight Restriction
```

### What This Source Provides to Pilots
- **Required pre-flight reading** per FAR 91.103
- Runway/taxiway/airport closures → Landing/departure planning
- NAVAID outages → Approach capability, backup planning
- Lighting outages → Night operations
- TFRs → Route deviations
- Construction/cranes → Obstacle awareness
- GPS interference → RNAV approach availability

### Known Limitations
- Traditional format is cryptic (abbreviated text)
- No universal structured JSON standard yet (NMS transitioning)
- Volume is very high — need aggressive filtering and deduplication
- Some NOTAMs remain active long after expiration (stale data)
- Replacement NOTAMs don't always cancel the original

---

## 4. Airport Status API — ASWS

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Airport Status Web Service (ASWS) |
| **Publisher** | FAA |
| **Update Frequency** | Real-time |
| **Data Type** | Current airport delay/closure status |
| **Cost** | Free |

### Access
| Field | Value |
|-------|-------|
| **API Portal** | https://api.faa.gov/s/ |
| **GitHub** | https://github.com/Federal-Aviation-Administration/ASWS |
| **Swagger Docs** | https://app.swaggerhub.com/apis/FAA/ASWS |
| **Authentication** | API key required (register at FAA API portal) |

### API Details
```
Base URL: https://nasstatus.faa.gov/api/airport-status-information

Alternative endpoint (legacy):
GET https://soa.smext.faa.gov/asws/api/airport/status/{airportCode}

Headers:
  X-API-Key: your_api_key

Response Format: JSON

Example Response:
{
  "Name": "Los Angeles International",
  "IATA": "LAX",
  "ICAO": "KLAX",
  "City": "Los Angeles",
  "State": "CA",
  "Delay": true,
  "Status": [{
    "Type": "Ground Delay",
    "Reason": "WEATHER / LOW CEILINGS",
    "AvgDelay": "45 minutes",
    "EndTime": ""
  }]
}
```

### Coverage
- **Major US airports only** (~77 airports tracked by ATCSCC)
- Does NOT cover small/regional airports
- Does NOT cover military airfields

### What This Source Provides to Pilots
- Ground delay programs → ETA adjustments, fuel planning
- Ground stops → Departure hold, possible divert
- Airport closures → Alternate planning
- Delay reasons → Weather vs. volume vs. equipment

### Known Limitations
- Only covers major airports (OEP-35 and some additional)
- Status can lag actual conditions by several minutes
- "No delay" status doesn't mean no delays (just no formal program)
- API rate limits may apply

---

## 5. NASR — National Airspace System Resources

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | National Airspace System Resources Subscription |
| **Publisher** | FAA Aeronautical Information Services (AIS) |
| **Update Frequency** | 28-day AIRAC cycle |
| **Data Type** | Complete US aeronautical database (baseline data) |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **Download URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/NASR_Subscription/ |
| **Current cycle** | Navigate to latest date folder (e.g., `/2026-01-22/`) |
| **Online Browser** | https://enasr.faa.gov/ (eNASR — search current/next/pre-chart cycle) |
| **Authentication** | None required |
| **File Size** | ~500MB+ per cycle (all files combined) |

### Available File Formats
| Format | Description | Best For |
|--------|-------------|----------|
| CSV (pipe-delimited) | Tabular data with `|` separator | Parsing APT, RWY, FRQ records |
| AIXM 5.1 (XML/GML) | FAA AIXM for airports, navaids, ASOS, airways | Standards-compliant XML processing |
| Legacy TXT | Fixed-width text files | Legacy system compatibility |
| ESRI Shapefile | GIS data for class airspace | Spatial analysis, PostGIS import |

### Key Data Files
| File | Content | Pilot Use |
|------|---------|-----------|
| **APT_BASE.csv** | Airport records (one per airport) | Airport lookup, basic info |
| **APT_RWY.csv** | Runway records | Runway dimensions, surface, lighting |
| **APT_RWY_END.csv** | Runway end records | Approach lights, VGSI, displaced threshold |
| **APT_FRQ.csv** | Frequency records | Tower, Ground, ATIS, CTAF freqs |
| **APT_RMK.csv** | Airport remarks | Special notices, operational notes |
| **APT_SVC.csv** | Airport services | Fuel, repair, customs |
| **NAV_BASE.csv** | NAVAID records | VOR, NDB, ILS positions and frequencies |
| **FIX_BASE.csv** | Waypoint/fix records | Terminal and enroute fixes |
| **ATS_BASE.csv** | Airway records | Victor, Jet, RNAV routes |
| **ARB.shp** | Airspace boundaries | Class B/C/D boundaries for PostGIS |
| **WXL_BASE.csv** | Weather stations | ASOS/AWOS info |

### CSV Field Delimiter
- **Delimiter:** Pipe character `|`
- **Text qualifier:** None (some fields may contain commas)
- **Header row:** Yes (first row contains field names)
- **Encoding:** ASCII / UTF-8

### Sample APT_BASE.csv Fields (abbreviated)
```
SITE_NO|LID|STATE|CITY|FACILITY_NAME|TYPE|OWNERSHIP|USE|LATITUDE|LONGITUDE|ELEV|...
01818.*A|LAX|CA|LOS ANGELES|LOS ANGELES INTL|AIRPORT|PU|PU|33-56-33.0120N|118-24-28.8000W|126|...
```

### Coordinate Format (DMS to Decimal conversion)
```
NASR format: 33-56-33.0120N
Conversion:  33 + (56/60) + (33.0120/3600) = 33.942503 (positive for N)

NASR format: 118-24-28.8000W
Conversion:  118 + (24/60) + (28.8000/3600) = 118.408000 (negative for W)
```

### What This Source Provides to Pilots
- **Complete baseline** for all ~19,000+ US airports
- All physical runway data for performance calculations
- All communication frequencies for comm setup
- All NAVAID data for navigation planning
- Airspace boundaries for clearance requirements
- Weather station info for weather briefing

### Known Limitations
- Only updates every 28 days (changes between cycles captured by NFDD)
- Large download size (~500MB)
- DMS coordinate format requires conversion
- Some field codes require lookup tables (available in documentation)
- File structure can change between cycles (check field names)

---

## 6. CIFP — Coded Instrument Flight Procedures

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Coded Instrument Flight Procedures |
| **Publisher** | FAA Aeronautical Information Services (AIS) |
| **Update Frequency** | 28-day AIRAC cycle |
| **Data Type** | Machine-readable instrument procedures (SIDs, STARs, approaches) |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **Download URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/cifp/download/ |
| **Authentication** | None required |
| **File format** | Single ZIP containing ARINC 424-18 text file |

### Data Format — ARINC 424 Version 18
- **Format:** Fixed-width text (132 characters per record)
- **Standard:** ARINC Specification 424 (industry standard for FMS databases)
- **Parser needed:** Custom fixed-width parser with record type awareness

### Record Types (Key ones for this system)
| Code | Record Type | Content |
|------|------------|---------|
| PA | Airport Reference | Airport data for procedure design |
| PG | Runway | Runway data for procedures |
| PD | SID | Standard Instrument Departure legs |
| PE | STAR | Standard Terminal Arrival legs |
| PF | Approach | Instrument Approach Procedure legs |
| PI | Localizer/GS | ILS component data |
| PN | NDB NAVAID | NDB data |
| PV | VOR NAVAID | VOR/DME data |
| PC | Waypoint | Terminal waypoints |
| EA | Enroute Airway | Airway segments |
| UC | Restrictive Airspace | MOA, Restricted, Prohibited |

### Sample ARINC 424 Record
```
SUSAP KLAXK2GIGGN RW24R  010GIGGN D D   24010 0850  2320+01660     18000                     259171907
│    │    │       │      │                                                                    │
│    │    │       │      └── Sequence number                                                  └── Cycle date
│    │    │       └── Transition ID (runway)
│    │    └── Procedure ID (GIGGN = SID name)
│    └── Airport (KLAX)
└── Record type + area code (SID)
```

### What This Source Provides to Pilots
- Every IFR procedure flown in the US (SIDs, STARs, approaches)
- Procedure legs with course, altitude, speed constraints
- Missed approach procedures
- Minimum altitudes (MEA, MOCA, MSA)
- This data is what goes into the FMS — any change here means FMS update needed

### Known Limitations
- ARINC 424 is complex — many record types and subtypes
- Fixed-width parsing is fragile (column positions are critical)
- Need to track record continuations (multi-line records)
- Requires ARINC 424 specification document for full field definitions
- Some procedure design details need aviation expertise to interpret

---

## 7. d-TPP — Digital Terminal Procedures

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Digital Terminal Procedures Publication |
| **Publisher** | FAA Aeronautical Information Services (AIS) |
| **Update Frequency** | 28-day AIRAC cycle |
| **Data Type** | Instrument procedure charts (PDF) with XML metadata |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **Download URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dtpp/ |
| **Search Tool** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dtpp/search/ |
| **Authentication** | None required |
| **Published** | 20 days prior to effective date |

### Download Structure
The download page offers ZIP files per cycle:
- **Complete set** — All procedure charts (very large, ~2GB+)
- **By volume** — Regional subsets (NE, SE, NC, SC, NW, SW, EC, AK, PAC)
- **"E" ZIP** — XML metadata + Compare Files (THIS IS WHAT WE NEED for change tracking)

### XML Metadata (from "E" ZIP)
```xml
<digital_tpp>
  <state_code ID="CA" state_fullname="CALIFORNIA">
    <city_name ID="LOS ANGELES">
      <airport_name ID="LOS ANGELES INTL" icao_ident="KLAX" apt_ident="LAX">
        <record>
          <chartseq>10100</chartseq>
          <chart_code>IAP</chart_code>
          <chart_name>ILS OR LOC RWY 24R</chart_name>
          <useraction>A</useraction>    <!-- A=Added, C=Changed, D=Deleted -->
          <pdf_name>00293IL24R.PDF</pdf_name>
          <cn_flg>N</cn_flg>
          <cnsection></cnsection>
          <cnpage></cnpage>
          <bvsection>L</bvsection>
          <bvpage>31</bvpage>
          <procuid>P_KLAX_ILS24R</procuid>
          <two_colored>N</two_colored>
          <civil>Y</civil>
          <faession>20260123</faession>   <!-- AIRAC effective date -->
        </record>
      </airport_name>
    </city_name>
  </state_code>
</digital_tpp>
```

### Change Tracking via `useraction` Field
| Value | Meaning | Action |
|-------|---------|--------|
| `A` | Added | New procedure — notify pilots |
| `C` | Changed | Amended procedure — pilots need updated chart |
| `D` | Deleted | Procedure removed — notify pilots |
| (blank) | No change | No action needed |

### What This Source Provides to Pilots
- Actual charts for approach briefing (PDF)
- New/amended/deleted procedures each cycle
- Airport diagrams (taxiway/runway layout)
- Takeoff minimums and obstacle departure procedures (TOMP)
- Charted Visual Flight Procedures (CVFP)

### Known Limitations
- Charts are PDF (not machine-parseable for procedure details — use CIFP for that)
- XML metadata tracks what changed, but not HOW it changed (no diff of minimums, etc.)
- Very large download if getting full chart set
- Georeferenced versions available but require additional processing

---

## 8. Chart Supplement / AFD

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Chart Supplement (formerly Airport/Facility Directory — AFD) |
| **Publisher** | FAA Aeronautical Information Services (AIS) |
| **Update Frequency** | 56-day cycle |
| **Data Type** | Airport directory with operational remarks and services |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **Download URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dafd/ |
| **Search Tool** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/dafd/search/ |
| **Authentication** | None required |

### Regional Volumes
| Volume | Coverage |
|--------|----------|
| Pacific | HI, Pacific territories |
| Northwest | WA, OR, ID, MT, WY |
| North Central | MN, WI, MI, IA, MO, IL, IN, OH, NE, SD, ND, KS |
| South Central | TX, OK, AR, LA, MS, TN, AL |
| Southwest | CA, NV, UT, AZ, CO, NM |
| East Central | PA, NY, NJ, DE, MD, DC, VA, WV, KY |
| Southeast | FL, GA, SC, NC |

### Data Format
- **PDF:** Individual PDFs and complete regional volumes
- **XML database:** Available in Application Data zip file

### What This Source Provides to Pilots
- Airport remarks and special notices not in NASR
- Detailed communication procedures
- Airport services (fuel types, repair, customs, oxygen)
- TEC (Tower Enroute Control) routes
- Preferred IFR routes
- Sunrise/sunset tables
- VFR waypoints

### Known Limitations
- 56-day cycle (slower updates than NASR)
- PDF format requires OCR or text extraction for parsing
- XML version may not contain all remarks from PDF
- Regional organization means searching across volumes

---

## 9. TFR — Temporary Flight Restrictions

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Temporary Flight Restrictions |
| **Publisher** | FAA |
| **Update Frequency** | Real-time |
| **Data Type** | Active flight restrictions with spatial boundaries |
| **Cost** | Free / Public |

### Access
| Field | Value |
|-------|-------|
| **Graphic TFR Map** | https://tfr.faa.gov/tfr3/ |
| **Data Catalog** | https://catalog.data.faa.gov/dataset/activity/temporary-flight-restriction-list-- |
| **Via NOTAMs** | TFRs are also published as FDC NOTAMs |
| **Authentication** | None required |

### TFR Types
| Type | Example | Pilot Impact |
|------|---------|-------------|
| VIP | Presidential movement | Airspace closure, rerouting |
| Stadium | NFL/MLB/NCAA games | 3nm radius, SFC-3000 AGL |
| Emergency | Wildfire, disaster | Varies, often large area |
| Special Event | Airshow, space launch | Varies by event |
| National Security | Ongoing | Permanent or long-duration |

### What This Source Provides to Pilots
- Active flight restrictions that override normal airspace rules
- Boundary coordinates for route planning
- Time windows for planning
- Violation = enforcement action, certificate action, or military interception

---

## 10. SWIM SCDS — System Wide Information Management

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | System Wide Information Management — Cloud Distribution Service |
| **Publisher** | FAA |
| **Update Frequency** | Real-time / Near real-time |
| **Data Type** | Aeronautical, flight, weather, and surveillance data |
| **Cost** | Free (requires agreement) |

### Access
| Field | Value |
|-------|-------|
| **Program Page** | https://www.faa.gov/air_traffic/technology/swim |
| **SCDS** | Cloud-based public access to SWIM data |
| **STDDS** | https://www.faa.gov/air_traffic/technology/swim/stdds |
| **Agreement Portal** | https://www.faa.gov/air_traffic/technology/swim/products/get_connected |
| **Authentication** | SWIM agreement required, Solace JMS credentials |
| **Technology** | Solace JMS messaging (Java Message Service) |
| **Documentation** | SCDS Guideline Document v1.1 (updated Sept 2024) |

### STDDS Sub-Services
| Service | Content |
|---------|---------|
| ASDE-X | Airport Surface Detection Equipment data |
| SMES | Surface Movement Event Service (OOOI events, position reports) |
| TAIS | Terminal Automation (STARS data, track and flight plan, alerts) |

### What This Source Provides
- Real-time surface movement data
- TRACON/terminal automation data
- More useful for dispatch and ops than direct pilot briefing

### Known Limitations
- Requires formal agreement with FAA
- JMS messaging requires Java client or Solace SDK
- Complex setup compared to REST APIs
- High data volume — need filtering

---

## 11. FAA AIS Open Data — ArcGIS Portal

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | FAA AIS Open Data Portal |
| **Publisher** | FAA via Esri ArcGIS Hub |
| **Update Frequency** | 28-day cycle (aligned with NASR) |
| **Data Type** | GIS-ready airport, runway, airspace, navaid, obstacle data |
| **Cost** | Free / Public domain |

### Access
| Field | Value |
|-------|-------|
| **Main Portal** | https://adds-faa.opendata.arcgis.com/ |
| **Legacy Portal** | https://ais-faa.opendata.arcgis.com/ |
| **Data.gov** | https://catalog.data.gov/dataset/aviation-facilities1 |
| **Authentication** | None required |

### Available Formats
- Shapefile (.shp)
- File Geodatabase (.gdb)
- GeoJSON
- KML / KMZ
- CSV
- REST API (ArcGIS Feature Service)

### Key Datasets
| Dataset | Content |
|---------|---------|
| Aviation Facilities | Airport points with attributes |
| Runways | Runway lines/polygons |
| Airspace Boundary | Class B/C/D/E boundaries |
| Digital Obstacle File | Obstacle points |
| NAVAIDs | VOR/NDB/TACAN points |

### REST API Example
```
GET https://services6.arcgis.com/.../FeatureServer/0/query
    ?where=STATE='CA'
    &outFields=*
    &f=geojson
```

### What This Source Provides
- GIS-ready data for direct import into PostGIS
- Pre-computed spatial features (no coordinate conversion needed)
- Useful for spatial queries (airports within radius, route corridor analysis)

---

## 12. NAS Status / ASPM

### NAS Status
| Field | Value |
|-------|-------|
| **URL** | https://nasstatus.faa.gov/ |
| **API** | https://nasstatus.faa.gov/api/airport-status-information |
| **Content** | Ground delay programs, airport volumes, real-time NAS status |

### ASPM (Aviation System Performance Metrics)
| Field | Value |
|-------|-------|
| **URL** | https://aspm.faa.gov/ |
| **Authentication** | Registered username/password required (request from FAA) |
| **Content** | Airport and airline performance data, delay statistics |
| **Update Frequency** | Daily |

---

## 13. FAA 5010 Airport Master Record

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | FAA Form 5010 — Airport Master Record |
| **Publisher** | FAA |
| **Access** | Airport Data and Information Portal (ADIP) |
| **Content** | Complete facility data, ownership, services, based aircraft |
| **Note** | Data is included in NASR subscription (APT files) |
| **Legacy** | Paper forms 5010-1 through 5010-5 cancelled, now electronic only |
| **Documentation** | Advisory Circular AC 150/5200-35A (field definitions) |

---

## 14. Digital Charts — VFR/IFR

### VFR Raster Charts
| Field | Value |
|-------|-------|
| **URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/vfr/ |
| **Content** | Sectional, Terminal Area, Helicopter Route charts |
| **Format** | GeoTIFF (300 dpi, 8-bit color) |
| **Update Frequency** | 56-day cycle |

### IFR Enroute Charts
| Field | Value |
|-------|-------|
| **URL** | https://www.faa.gov/air_traffic/flight_info/aeronav/digital_products/ifr/ |
| **Content** | Low altitude, high altitude enroute charts |
| **Format** | Raster (GeoTIFF) and vector |
| **Update Frequency** | 56-day cycle |

---

## 15. ADDS — Aviation Weather

### Overview
| Field | Value |
|-------|-------|
| **Full Name** | Aviation Digital Data Service |
| **URL** | https://www.aviationweather.gov/ |
| **Publisher** | NWS Aviation Weather Center + NCAR |
| **Update Frequency** | Real-time |
| **Content** | METARs, TAFs, PIREPs, AIRMETs, SIGMETs, winds aloft, icing, turbulence |
| **Format** | Text (raw weather), XML, JSON (API) |
| **Cost** | Free / Public |

### API Access
```
METAR: https://aviationweather.gov/api/data/metar?ids=KLAX
TAF:   https://aviationweather.gov/api/data/taf?ids=KLAX
```

---

## APPENDIX: API Key Registration Summary

| Source | Requires API Key? | Where to Register |
|--------|-------------------|-------------------|
| NFDD | No | — |
| Daily DOF | No | — |
| NOTAMs (FAA API) | **Yes** | https://api.faa.gov/s/ |
| Airport Status (ASWS) | **Yes** | https://api.faa.gov/s/ |
| NASR | No | — |
| CIFP | No | — |
| d-TPP | No | — |
| Chart Supplement | No | — |
| TFR | No | — |
| SWIM SCDS | **Yes (Agreement)** | https://www.faa.gov/air_traffic/technology/swim/products/get_connected |
| AIS Open Data | No | — |
| ASPM | **Yes (Username)** | Request from FAA |
| ADDS Weather | No | — |

---

## APPENDIX: Update Frequency Quick Reference

| Frequency | Sources |
|-----------|---------|
| **Real-time** | NOTAMs, Airport Status API, TFRs, SWIM/SCDS, ADDS Weather |
| **Daily** | NFDD, Daily DOF |
| **28-day AIRAC** | NASR, CIFP, d-TPP, AIS Open Data |
| **56-day** | Chart Supplement, DOF (regular), VFR/IFR Charts |

### 2026 AIRAC Effective Dates
Jan 23, Feb 20, Mar 20, Apr 17, May 15, Jun 12, Jul 10, Aug 7, Sep 4, Oct 2, Oct 30, Nov 27, Dec 25
