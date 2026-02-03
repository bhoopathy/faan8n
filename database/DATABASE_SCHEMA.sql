-- ============================================================================
-- FAA Airport Data Daily Change Tracking — Database Schema
-- Pilot-Focused Cockpit Information System
--
-- Database: PostgreSQL 15+ with PostGIS extension
-- Version: 1.0
-- Created: 2026-02-02
-- ============================================================================

-- Enable PostGIS for spatial data (lat/lon, airspace boundaries, obstacle positions)
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- ENUMS — Standardized values used across tables
-- ============================================================================

CREATE TYPE airport_type AS ENUM (
    'AIRPORT', 'HELIPORT', 'SEAPLANE_BASE', 'ULTRALIGHT', 'GLIDERPORT', 'BALLOONPORT', 'STOLPORT'
);

CREATE TYPE airport_ownership AS ENUM (
    'PUBLIC', 'PRIVATE', 'MILITARY', 'JOINT_USE'
);

CREATE TYPE airport_use AS ENUM (
    'PUBLIC', 'PRIVATE', 'MILITARY'
);

CREATE TYPE runway_surface AS ENUM (
    'ASPH', 'CONC', 'ASPH_CONC', 'TURF', 'GRVL', 'DIRT', 'WATER', 'SAND', 'SNOW', 'ICE', 'MAT', 'TREATED', 'OTHER'
);

CREATE TYPE runway_condition AS ENUM (
    'GOOD', 'FAIR', 'POOR', 'CLOSED', 'UNKNOWN'
);

CREATE TYPE runway_marking AS ENUM (
    'VISUAL', 'NON_PRECISION', 'PRECISION', 'NONE', 'BUOYS', 'OTHER'
);

CREATE TYPE approach_light_system AS ENUM (
    'ALSF1', 'ALSF2', 'SSALR', 'SSALF', 'MALSF', 'MALSR', 'MALS', 'ODALS', 'RAIL',
    'LDIN', 'NEON', 'NONE', 'OTHER'
);

CREATE TYPE vgsi_type AS ENUM (
    'VASI_2L', 'VASI_4L', 'VASI_2R', 'VASI_4R', 'VASI_6L', 'VASI_12', 'VASI_16',
    'PAPI_2L', 'PAPI_4L', 'PAPI_2R', 'PAPI_4R',
    'TRICOLOR_VASI', 'PNIL', 'NONE', 'OTHER'
);

CREATE TYPE navaid_type AS ENUM (
    'VOR', 'VORTAC', 'VOR_DME', 'TACAN', 'NDB', 'NDB_DME',
    'ILS', 'LOC', 'LOC_DME', 'LDA', 'SDF', 'GS', 'DME', 'MARKER',
    'OUTER_MARKER', 'MIDDLE_MARKER', 'INNER_MARKER'
);

CREATE TYPE frequency_type AS ENUM (
    'ATIS', 'CTAF', 'UNICOM', 'MULTICOM',
    'TWR', 'GND', 'CD', 'APCH', 'DEP',
    'FSS', 'AWOS', 'ASOS', 'CLASS_B', 'CLASS_C', 'CLASS_D',
    'EMERG', 'MISC', 'OTHER'
);

CREATE TYPE procedure_type AS ENUM (
    'SID', 'STAR', 'IAP_ILS', 'IAP_LOC', 'IAP_VOR', 'IAP_NDB',
    'IAP_RNAV_GPS', 'IAP_RNAV_RNP', 'IAP_LDA', 'IAP_SDF', 'IAP_VISUAL',
    'ODP', 'CVFP', 'OTHER'
);

CREATE TYPE airspace_class AS ENUM (
    'A', 'B', 'C', 'D', 'E2', 'E3', 'E4', 'G',
    'MOA', 'RESTRICTED', 'PROHIBITED', 'WARNING', 'ALERT', 'TFR', 'OTHER'
);

CREATE TYPE obstacle_type AS ENUM (
    'TOWER', 'BLDG', 'STACK', 'CRANE', 'POLE', 'ANTENNA', 'SIGN',
    'TANK', 'WINDMILL', 'BRIDGE', 'CATENARY', 'VEGETATION', 'TERRAIN', 'OTHER'
);

CREATE TYPE obstacle_lighting AS ENUM (
    'RED', 'DUAL_RED_WHITE', 'WHITE_STROBE', 'HIGH_INTENSITY',
    'MEDIUM_INTENSITY', 'LOW_INTENSITY', 'NONE', 'UNKNOWN'
);

CREATE TYPE obstacle_marking AS ENUM (
    'PAINTED', 'FLAGGED', 'LIGHTED', 'PAINTED_FLAGGED', 'PAINTED_LIGHTED',
    'FLAGGED_LIGHTED', 'PAINTED_FLAGGED_LIGHTED', 'NONE', 'UNKNOWN'
);

CREATE TYPE data_source AS ENUM (
    'NASR', 'NFDD', 'DAILY_DOF', 'DOF_56DAY', 'NOTAM', 'CIFP', 'DTPP',
    'CHART_SUPPLEMENT', 'AIRPORT_STATUS_API', 'SWIM', 'TFR_FEED',
    'AIS_OPEN_DATA', 'MANUAL_ENTRY'
);

CREATE TYPE operational_impact AS ENUM (
    'CRITICAL', 'SIGNIFICANT', 'MODERATE', 'MINOR'
);

CREATE TYPE change_type AS ENUM (
    'CLOSURE', 'NEW', 'AMENDED', 'TEMPORARY', 'PERMANENT', 'REMOVED'
);

CREATE TYPE flight_phase AS ENUM (
    'PREFLIGHT', 'DEPARTURE', 'ENROUTE', 'ARRIVAL', 'GROUND_OPS', 'ALL'
);

CREATE TYPE conflict_type AS ENUM (
    'VALUE_MISMATCH', 'TEMPORAL_OVERLAP', 'SOURCE_DESYNC',
    'PROCEDURE_OBSTACLE', 'FREQUENCY_COLLISION', 'IDENTIFIER_MISMATCH'
);

CREATE TYPE conflict_severity AS ENUM (
    'CRITICAL', 'HIGH', 'MEDIUM', 'LOW'
);

CREATE TYPE conflict_status AS ENUM (
    'OPEN', 'IN_REVIEW', 'RESOLVED', 'DEFERRED', 'ESCALATED'
);

CREATE TYPE sync_status AS ENUM (
    'RUNNING', 'SUCCESS', 'PARTIAL_FAILURE', 'FAILED'
);

CREATE TYPE notam_status AS ENUM (
    'ACTIVE', 'EXPIRED', 'CANCELLED', 'REPLACED'
);


-- ============================================================================
-- CORE TABLES — Baseline Airport Data (from NASR)
-- ============================================================================

-- -------------------------------------------------
-- AIRPORTS — Master airport table
-- -------------------------------------------------
CREATE TABLE airports (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    faa_id              VARCHAR(4) NOT NULL,           -- FAA Location ID (e.g., "LAX")
    icao_code           VARCHAR(4),                     -- ICAO code (e.g., "KLAX")
    iata_code           VARCHAR(3),                     -- IATA code (e.g., "LAX")
    faa_site_number     VARCHAR(20),                    -- FAA site number (e.g., "01818.*A")

    -- Basic Info
    name                VARCHAR(200) NOT NULL,          -- Official airport name
    airport_type        airport_type NOT NULL,
    ownership           airport_ownership,
    facility_use        airport_use,

    -- Location
    city                VARCHAR(100),
    state               VARCHAR(2),                     -- 2-letter state code
    county              VARCHAR(100),
    region              VARCHAR(5),                     -- FAA region code
    latitude            DOUBLE PRECISION NOT NULL,      -- Decimal degrees
    longitude           DOUBLE PRECISION NOT NULL,      -- Decimal degrees
    geom                GEOMETRY(Point, 4326),          -- PostGIS point
    elevation_msl_ft    INTEGER,                        -- Field elevation MSL
    magnetic_variation   VARCHAR(10),                    -- e.g., "13W" (13 degrees west)

    -- Operational
    status              VARCHAR(20) DEFAULT 'OPEN',     -- OPEN, CLOSED, INDEFINITELY_CLOSED
    activation_date     DATE,

    -- Services
    fuel_types          VARCHAR(50),                    -- e.g., "100LL,JET-A"
    has_customs         BOOLEAN DEFAULT FALSE,
    has_military_joint_use BOOLEAN DEFAULT FALSE,

    -- Traffic
    based_aircraft      INTEGER,
    annual_operations   INTEGER,
    traffic_pattern_altitude_ft INTEGER,

    -- Metadata
    source              data_source DEFAULT 'NASR',
    airac_cycle         VARCHAR(10),                    -- e.g., "2601"
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE,

    CONSTRAINT uk_airports_faa_id UNIQUE (faa_id)
);

CREATE INDEX idx_airports_icao ON airports(icao_code);
CREATE INDEX idx_airports_iata ON airports(iata_code);
CREATE INDEX idx_airports_state ON airports(state);
CREATE INDEX idx_airports_geom ON airports USING GIST(geom);
CREATE INDEX idx_airports_active ON airports(is_active) WHERE is_active = TRUE;


-- -------------------------------------------------
-- RUNWAYS — Physical runway data
-- -------------------------------------------------
CREATE TABLE runways (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),
    runway_id           VARCHAR(10) NOT NULL,           -- e.g., "09/27", "04L/22R"

    -- Physical
    length_ft           INTEGER,
    width_ft            INTEGER,
    surface             runway_surface,
    surface_condition    runway_condition DEFAULT 'UNKNOWN',
    surface_treatment   VARCHAR(50),                    -- e.g., "GROOVED"

    -- Weight Bearing
    pcn                 VARCHAR(30),                    -- Pavement Classification Number
    weight_limit_sw_lbs INTEGER,                        -- Single wheel
    weight_limit_dw_lbs INTEGER,                        -- Dual wheel
    weight_limit_dt_lbs INTEGER,                        -- Dual tandem
    weight_limit_ddw_lbs INTEGER,                       -- Double dual wheel

    -- Arresting Systems
    arresting_device    VARCHAR(50),

    -- Metadata
    source              data_source DEFAULT 'NASR',
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE,

    CONSTRAINT uk_runways UNIQUE (airport_id, runway_id)
);

CREATE INDEX idx_runways_airport ON runways(airport_id);


-- -------------------------------------------------
-- RUNWAY_ENDS — Data for each end of a runway
-- -------------------------------------------------
CREATE TABLE runway_ends (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    runway_id           UUID NOT NULL REFERENCES runways(id),
    airport_id          UUID NOT NULL REFERENCES airports(id),
    designator          VARCHAR(4) NOT NULL,            -- e.g., "09", "27", "04L"

    -- Position
    latitude            DOUBLE PRECISION,
    longitude           DOUBLE PRECISION,
    geom                GEOMETRY(Point, 4326),
    elevation_ft        DOUBLE PRECISION,               -- Runway end elevation MSL
    tdz_elevation_ft    DOUBLE PRECISION,               -- Touchdown zone elevation

    -- Displaced Threshold
    displaced_threshold_ft INTEGER DEFAULT 0,

    -- Approach Lighting
    approach_lights     approach_light_system DEFAULT 'NONE',
    reil                BOOLEAN DEFAULT FALSE,          -- Runway End Identifier Lights

    -- Visual Glide Slope
    vgsi_type           vgsi_type DEFAULT 'NONE',
    vgsi_angle          DOUBLE PRECISION,               -- Glide path angle (degrees)

    -- Markings
    marking_type        runway_marking DEFAULT 'NONE',
    marking_condition   VARCHAR(20),

    -- Lighting
    edge_lights         VARCHAR(20),                    -- HIGH, MEDIUM, LOW, NONE
    centerline_lights   BOOLEAN DEFAULT FALSE,
    tdz_lights          BOOLEAN DEFAULT FALSE,

    -- Approach Info
    true_heading        DOUBLE PRECISION,               -- Degrees true
    traffic_pattern     VARCHAR(5) DEFAULT 'LEFT',      -- LEFT or RIGHT

    -- Instrument Approach
    ils_type            VARCHAR(20),                    -- ILS category if applicable
    glideslope_angle    DOUBLE PRECISION,

    -- Metadata
    source              data_source DEFAULT 'NASR',
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE,

    CONSTRAINT uk_runway_ends UNIQUE (runway_id, designator)
);

CREATE INDEX idx_runway_ends_runway ON runway_ends(runway_id);
CREATE INDEX idx_runway_ends_airport ON runway_ends(airport_id);


-- -------------------------------------------------
-- FREQUENCIES — Communication frequencies
-- -------------------------------------------------
CREATE TABLE frequencies (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),

    freq_type           frequency_type NOT NULL,
    frequency_mhz       DECIMAL(8,3) NOT NULL,          -- e.g., 118.250
    frequency_name      VARCHAR(100),                   -- e.g., "ATIS", "Los Angeles Tower"

    -- Operational Details
    hours_of_operation  VARCHAR(100),                   -- e.g., "0600-2200 LOCAL", "24HR"
    sector_description  VARCHAR(200),                   -- e.g., "East arrivals", "North side"
    altitude_description VARCHAR(100),                  -- e.g., "Below FL240"

    -- Metadata
    source              data_source DEFAULT 'NASR',
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE
);

CREATE INDEX idx_frequencies_airport ON frequencies(airport_id);
CREATE INDEX idx_frequencies_type ON frequencies(freq_type);


-- -------------------------------------------------
-- NAVAIDS — Navigation aids (VOR, NDB, ILS, etc.)
-- -------------------------------------------------
CREATE TABLE navaids (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    navaid_id           VARCHAR(10) NOT NULL,           -- FAA identifier (e.g., "LAX")
    name                VARCHAR(100) NOT NULL,
    navaid_type         navaid_type NOT NULL,

    -- Position
    latitude            DOUBLE PRECISION NOT NULL,
    longitude           DOUBLE PRECISION NOT NULL,
    geom                GEOMETRY(Point, 4326),
    elevation_msl_ft    INTEGER,

    -- Technical
    frequency_khz       DECIMAL(8,1),                   -- Frequency (kHz for NDB, MHz*1000 for VOR)
    frequency_mhz       DECIMAL(8,3),                   -- Frequency in MHz
    channel             VARCHAR(10),                    -- TACAN channel
    magnetic_variation   VARCHAR(10),

    -- Association
    associated_airport_id UUID REFERENCES airports(id),  -- For ILS, LOC associated with airport
    associated_runway_end VARCHAR(10),                   -- e.g., "09L" for ILS RWY 09L

    -- Status
    status              VARCHAR(20) DEFAULT 'OPERATIONAL',
    commissioned_date   DATE,
    decommission_date   DATE,

    -- Metadata
    source              data_source DEFAULT 'NASR',
    airac_cycle         VARCHAR(10),
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE,

    CONSTRAINT uk_navaids UNIQUE (navaid_id, navaid_type)
);

CREATE INDEX idx_navaids_geom ON navaids USING GIST(geom);
CREATE INDEX idx_navaids_airport ON navaids(associated_airport_id);
CREATE INDEX idx_navaids_type ON navaids(navaid_type);


-- -------------------------------------------------
-- AIRPORT_REMARKS — Important notes for pilots
-- -------------------------------------------------
CREATE TABLE airport_remarks (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),

    remark_type         VARCHAR(50),                    -- e.g., "A", "E" (NASR remark types)
    remark_text         TEXT NOT NULL,

    -- Metadata
    source              data_source DEFAULT 'NASR',
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE
);

CREATE INDEX idx_remarks_airport ON airport_remarks(airport_id);


-- -------------------------------------------------
-- AIRPORT_SERVICES — Fuel, repair, services
-- -------------------------------------------------
CREATE TABLE airport_services (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),

    service_type        VARCHAR(50) NOT NULL,           -- FUEL, REPAIR, OXYGEN, CUSTOMS, etc.
    service_description TEXT,
    provider_name       VARCHAR(200),
    contact_phone       VARCHAR(30),
    hours_of_operation  VARCHAR(100),

    -- Metadata
    source              data_source DEFAULT 'NASR',
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE
);

CREATE INDEX idx_services_airport ON airport_services(airport_id);


-- -------------------------------------------------
-- WEATHER_STATIONS — ASOS/AWOS at airports
-- -------------------------------------------------
CREATE TABLE weather_stations (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID REFERENCES airports(id),

    station_type        VARCHAR(20) NOT NULL,           -- ASOS, AWOS-1, AWOS-2, AWOS-3, etc.
    station_id          VARCHAR(10),                    -- e.g., "KLAX"
    frequency_mhz       DECIMAL(8,3),
    phone_number        VARCHAR(30),

    -- Position (if different from airport)
    latitude            DOUBLE PRECISION,
    longitude           DOUBLE PRECISION,
    elevation_ft        INTEGER,

    -- Metadata
    source              data_source DEFAULT 'NASR',
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE
);

CREATE INDEX idx_weather_airport ON weather_stations(airport_id);


-- ============================================================================
-- PROCEDURES — Instrument Flight Procedures (from CIFP / d-TPP)
-- ============================================================================

-- -------------------------------------------------
-- PROCEDURES — SIDs, STARs, Instrument Approaches
-- -------------------------------------------------
CREATE TABLE procedures (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),

    procedure_type      procedure_type NOT NULL,
    procedure_name      VARCHAR(100) NOT NULL,          -- e.g., "ILS OR LOC RWY 24R"
    procedure_code      VARCHAR(20),                    -- CIFP procedure identifier
    amendment_number    VARCHAR(10),                    -- e.g., "AMDT 3"

    -- Runway Association
    runway_designator   VARCHAR(10),                    -- e.g., "24R"

    -- Procedure Details
    minimums_da_ft      INTEGER,                        -- Decision altitude (ILS)
    minimums_mda_ft     INTEGER,                        -- Minimum descent altitude (non-precision)
    minimums_visibility VARCHAR(20),                    -- e.g., "1/2 SM", "1800 RVR"
    missed_approach     TEXT,                           -- Missed approach instructions

    -- Chart Reference
    chart_name          VARCHAR(100),                   -- d-TPP chart file name
    chart_url           TEXT,                           -- URL to PDF chart

    -- Metadata
    source              data_source DEFAULT 'CIFP',
    airac_cycle         VARCHAR(10),
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE,

    CONSTRAINT uk_procedures UNIQUE (airport_id, procedure_type, procedure_name, airac_cycle)
);

CREATE INDEX idx_procedures_airport ON procedures(airport_id);
CREATE INDEX idx_procedures_type ON procedures(procedure_type);
CREATE INDEX idx_procedures_runway ON procedures(airport_id, runway_designator);


-- -------------------------------------------------
-- PROCEDURE_CHANGES — Track changes between AIRAC cycles
-- -------------------------------------------------
CREATE TABLE procedure_changes (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    procedure_id        UUID REFERENCES procedures(id),
    airport_id          UUID REFERENCES airports(id),

    change_cycle        VARCHAR(10) NOT NULL,           -- Cycle where change detected
    previous_cycle      VARCHAR(10),
    change_type         change_type NOT NULL,
    change_description  TEXT,                           -- What changed in plain English

    -- For pilot notes
    operational_impact  operational_impact DEFAULT 'MODERATE',
    pilot_action_required TEXT,                         -- What pilot should do

    -- Metadata
    detected_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_proc_changes_airport ON procedure_changes(airport_id);
CREATE INDEX idx_proc_changes_cycle ON procedure_changes(change_cycle);


-- ============================================================================
-- AIRSPACE — Boundaries and classifications
-- ============================================================================

CREATE TABLE airspace_boundaries (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    airspace_name       VARCHAR(200) NOT NULL,
    airspace_class      airspace_class NOT NULL,
    associated_airport_id UUID REFERENCES airports(id),

    -- Vertical Limits
    floor_ft_msl        INTEGER,                        -- Lower limit MSL (0 = surface)
    ceiling_ft_msl      INTEGER,                        -- Upper limit MSL
    floor_description   VARCHAR(50),                    -- e.g., "SFC", "1200 MSL"
    ceiling_description VARCHAR(50),                    -- e.g., "FL180", "5000 MSL"

    -- Boundary (spatial)
    boundary_geom       GEOMETRY(Polygon, 4326),        -- PostGIS polygon

    -- Operational
    controlling_agency  VARCHAR(200),
    effective_hours     VARCHAR(100),                   -- e.g., "24HR", "SUNRISE-SUNSET"

    -- Metadata
    source              data_source DEFAULT 'NASR',
    effective_date      DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE
);

CREATE INDEX idx_airspace_geom ON airspace_boundaries USING GIST(boundary_geom);
CREATE INDEX idx_airspace_airport ON airspace_boundaries(associated_airport_id);
CREATE INDEX idx_airspace_class ON airspace_boundaries(airspace_class);


-- ============================================================================
-- OBSTACLES — From Daily DOF
-- ============================================================================

CREATE TABLE obstacles (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    oas_number          VARCHAR(20) NOT NULL,           -- FAA Obstacle Accounting System number

    -- Position
    latitude            DOUBLE PRECISION NOT NULL,
    longitude           DOUBLE PRECISION NOT NULL,
    geom                GEOMETRY(Point, 4326),

    -- Physical
    obstacle_type       obstacle_type NOT NULL,
    height_agl_ft       INTEGER NOT NULL,               -- Height above ground level
    elevation_amsl_ft   INTEGER NOT NULL,               -- Top of obstacle MSL

    -- Safety
    lighting            obstacle_lighting DEFAULT 'UNKNOWN',
    marking             obstacle_marking DEFAULT 'UNKNOWN',
    horizontal_accuracy VARCHAR(10),                    -- Accuracy code
    vertical_accuracy   VARCHAR(10),

    -- Association
    nearest_airport_id  UUID REFERENCES airports(id),
    distance_from_airport_nm DOUBLE PRECISION,

    -- Status
    status              VARCHAR(20) DEFAULT 'VERIFIED', -- VERIFIED, UNVERIFIED, DISMANTLED
    verification_date   DATE,

    -- Metadata
    source              data_source DEFAULT 'DAILY_DOF',
    first_reported_date DATE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active           BOOLEAN DEFAULT TRUE,

    CONSTRAINT uk_obstacles UNIQUE (oas_number)
);

CREATE INDEX idx_obstacles_geom ON obstacles USING GIST(geom);
CREATE INDEX idx_obstacles_airport ON obstacles(nearest_airport_id);
CREATE INDEX idx_obstacles_type ON obstacles(obstacle_type);
CREATE INDEX idx_obstacles_height ON obstacles(height_agl_ft);


-- -------------------------------------------------
-- OBSTACLE_CHANGES — Track daily obstacle changes
-- -------------------------------------------------
CREATE TABLE obstacle_changes (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    obstacle_id         UUID REFERENCES obstacles(id),
    oas_number          VARCHAR(20),

    change_date         DATE NOT NULL,
    change_type         change_type NOT NULL,           -- NEW, AMENDED, REMOVED

    -- What changed
    field_changed       VARCHAR(50),
    old_value           TEXT,
    new_value           TEXT,

    -- Pilot Impact
    operational_impact  operational_impact DEFAULT 'MODERATE',
    affects_departure_procedure BOOLEAN DEFAULT FALSE,
    affects_approach_procedure BOOLEAN DEFAULT FALSE,
    affected_airports   TEXT[],                         -- Array of airport FAA IDs within range

    -- Metadata
    source              data_source DEFAULT 'DAILY_DOF',
    detected_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_obs_changes_date ON obstacle_changes(change_date);
CREATE INDEX idx_obs_changes_obstacle ON obstacle_changes(obstacle_id);


-- ============================================================================
-- OPERATIONAL — Real-time data (NOTAMs, Status, TFRs)
-- ============================================================================

-- -------------------------------------------------
-- NOTAMS — Notices to Air Missions
-- -------------------------------------------------
CREATE TABLE notams (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    notam_id            VARCHAR(30) NOT NULL,           -- e.g., "02/123"

    -- Association
    airport_id          UUID REFERENCES airports(id),
    facility_id         VARCHAR(10),                    -- FAA facility identifier

    -- NOTAM Content
    notam_type          VARCHAR(20),                    -- FDC, NOTAM-D, POINTER, etc.
    classification      VARCHAR(20),                    -- Airport, Airspace, NAV, etc.
    notam_text          TEXT NOT NULL,                  -- Full NOTAM text

    -- Parsed Fields (extracted from text for structured queries)
    entity_affected     VARCHAR(50),                    -- RWY, TWY, NAV, APRT, OBST, etc.
    entity_id           VARCHAR(20),                    -- e.g., "09/27" for runway
    condition           VARCHAR(100),                   -- e.g., "CLOSED", "U/S", "NOT STD"

    -- Time
    effective_start     TIMESTAMP WITH TIME ZONE NOT NULL,
    effective_end       TIMESTAMP WITH TIME ZONE,       -- NULL = until further notice
    schedule            TEXT,                           -- e.g., "DAILY 0800-1600"

    -- Pilot Categorization
    operational_impact  operational_impact DEFAULT 'MODERATE',
    change_type         change_type DEFAULT 'TEMPORARY',
    flight_phase        flight_phase DEFAULT 'ALL',

    -- Status
    status              notam_status DEFAULT 'ACTIVE',
    replaced_by         VARCHAR(30),                    -- Replacement NOTAM ID

    -- Metadata
    source              data_source DEFAULT 'NOTAM',
    issued_at           TIMESTAMP WITH TIME ZONE,
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT uk_notams UNIQUE (notam_id)
);

CREATE INDEX idx_notams_airport ON notams(airport_id);
CREATE INDEX idx_notams_status ON notams(status) WHERE status = 'ACTIVE';
CREATE INDEX idx_notams_effective ON notams(effective_start, effective_end);
CREATE INDEX idx_notams_impact ON notams(operational_impact);
CREATE INDEX idx_notams_entity ON notams(entity_affected, entity_id);


-- -------------------------------------------------
-- AIRPORT_STATUS_EVENTS — Real-time delays and closures
-- -------------------------------------------------
CREATE TABLE airport_status_events (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),

    -- Status
    event_type          VARCHAR(30) NOT NULL,           -- GROUND_DELAY, GROUND_STOP, CLOSURE, NONE
    delay_reason        VARCHAR(100),                   -- Weather, Volume, Runway, Equipment, etc.
    avg_delay_minutes   INTEGER,
    max_delay_minutes   INTEGER,

    -- Time
    started_at          TIMESTAMP WITH TIME ZONE,
    ended_at            TIMESTAMP WITH TIME ZONE,

    -- Metadata
    source              data_source DEFAULT 'AIRPORT_STATUS_API',
    captured_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_status_airport ON airport_status_events(airport_id);
CREATE INDEX idx_status_active ON airport_status_events(airport_id) WHERE ended_at IS NULL;


-- -------------------------------------------------
-- TFRS — Temporary Flight Restrictions
-- -------------------------------------------------
CREATE TABLE tfrs (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    notam_id            VARCHAR(30),                    -- Associated NOTAM

    -- TFR Details
    tfr_type            VARCHAR(30) NOT NULL,           -- VIP, STADIUM, EMERGENCY, SPECIAL_EVENT, SPACE_OPS
    description         TEXT,

    -- Spatial
    center_latitude     DOUBLE PRECISION,
    center_longitude    DOUBLE PRECISION,
    center_geom         GEOMETRY(Point, 4326),
    boundary_geom       GEOMETRY(Polygon, 4326),        -- TFR boundary
    radius_nm           DOUBLE PRECISION,
    floor_ft_msl        INTEGER,
    ceiling_ft_msl      INTEGER,

    -- Time
    effective_start     TIMESTAMP WITH TIME ZONE NOT NULL,
    effective_end       TIMESTAMP WITH TIME ZONE,
    schedule            TEXT,

    -- Status
    is_active           BOOLEAN DEFAULT TRUE,

    -- Metadata
    source              data_source DEFAULT 'TFR_FEED',
    last_updated        TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_tfrs_geom ON tfrs USING GIST(boundary_geom);
CREATE INDEX idx_tfrs_active ON tfrs(is_active) WHERE is_active = TRUE;
CREATE INDEX idx_tfrs_time ON tfrs(effective_start, effective_end);


-- ============================================================================
-- DAILY CHANGE TRACKING — NFDD changes
-- ============================================================================

-- -------------------------------------------------
-- NFDD_DAILY_CHANGES — Parsed NFDD daily digest entries
-- -------------------------------------------------
CREATE TABLE nfdd_daily_changes (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Identification
    nfdd_date           DATE NOT NULL,                  -- Publication date
    entry_number        INTEGER,                        -- Sequence within day

    -- What Changed
    entity_type         VARCHAR(30) NOT NULL,           -- AIRPORT, RUNWAY, NAVAID, FREQ, etc.
    entity_id           VARCHAR(30),                    -- Facility/entity identifier
    facility_faa_id     VARCHAR(10),                    -- Associated airport FAA ID
    airport_id          UUID REFERENCES airports(id),

    -- Change Details
    change_type         change_type NOT NULL,
    field_changed       VARCHAR(100),                   -- e.g., "RWY LENGTH", "TWR FREQ"
    old_value           TEXT,
    new_value           TEXT,
    effective_date      DATE,
    raw_text            TEXT,                           -- Original NFDD text

    -- Pilot Categorization
    operational_impact  operational_impact DEFAULT 'MODERATE',
    flight_phase        flight_phase DEFAULT 'ALL',

    -- Processing Status
    is_processed        BOOLEAN DEFAULT FALSE,          -- Has combiner processed this?
    has_conflict        BOOLEAN DEFAULT FALSE,          -- Conflict detected?
    conflict_id         UUID,                           -- Reference to data_conflicts

    -- Metadata
    source              data_source DEFAULT 'NFDD',
    ingested_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_nfdd_date ON nfdd_daily_changes(nfdd_date);
CREATE INDEX idx_nfdd_airport ON nfdd_daily_changes(airport_id);
CREATE INDEX idx_nfdd_unprocessed ON nfdd_daily_changes(is_processed) WHERE is_processed = FALSE;
CREATE INDEX idx_nfdd_conflicts ON nfdd_daily_changes(has_conflict) WHERE has_conflict = TRUE;


-- ============================================================================
-- CONFLICT DETECTION & RESOLUTION
-- ============================================================================

-- -------------------------------------------------
-- DATA_CONFLICTS — All detected conflicts between sources
-- -------------------------------------------------
CREATE TABLE data_conflicts (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Conflict Classification
    conflict_type       conflict_type NOT NULL,
    severity            conflict_severity NOT NULL,

    -- What Conflicts
    entity_type         VARCHAR(30) NOT NULL,           -- RUNWAY, FREQ, NAVAID, PROCEDURE, etc.
    entity_id           VARCHAR(30),
    field_name          VARCHAR(100),                   -- The specific field in conflict

    -- Associated Airport
    airport_faa_id      VARCHAR(10),
    airport_id          UUID REFERENCES airports(id),

    -- Source A (typically the newer/incoming data)
    source_a            data_source NOT NULL,
    source_a_value      TEXT,
    source_a_date       DATE,
    source_a_record_id  UUID,                           -- FK to the specific record

    -- Source B (typically the existing baseline)
    source_b            data_source NOT NULL,
    source_b_value      TEXT,
    source_b_date       DATE,
    source_b_record_id  UUID,

    -- Conflict Description
    description         TEXT NOT NULL,                  -- Human-readable explanation
    pilot_impact        TEXT,                           -- How this affects pilots

    -- Resolution
    status              conflict_status DEFAULT 'OPEN',
    resolution_action   VARCHAR(50),                    -- ACCEPT_A, ACCEPT_B, CORRECTED, DEFERRED, ESCALATED
    resolved_value      TEXT,                           -- The final resolved value
    resolved_by         VARCHAR(100),                   -- Username/person who resolved
    resolved_at         TIMESTAMP WITH TIME ZONE,
    resolution_notes    TEXT,

    -- Metadata
    detected_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    last_reviewed_at    TIMESTAMP WITH TIME ZONE,

    -- Pilot Note Blocking
    blocks_pilot_notes  BOOLEAN DEFAULT FALSE           -- If TRUE, data excluded from pilot notes
);

CREATE INDEX idx_conflicts_status ON data_conflicts(status) WHERE status = 'OPEN';
CREATE INDEX idx_conflicts_severity ON data_conflicts(severity);
CREATE INDEX idx_conflicts_airport ON data_conflicts(airport_id);
CREATE INDEX idx_conflicts_type ON data_conflicts(conflict_type);
CREATE INDEX idx_conflicts_blocking ON data_conflicts(blocks_pilot_notes) WHERE blocks_pilot_notes = TRUE;


-- ============================================================================
-- AUDIT TRAIL — Full change history
-- ============================================================================

-- -------------------------------------------------
-- CHANGE_HISTORY — Before/after for every data change
-- -------------------------------------------------
CREATE TABLE change_history (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- What Changed
    entity_table        VARCHAR(50) NOT NULL,           -- Table name (e.g., "airports", "runways")
    entity_id           UUID NOT NULL,                  -- PK of the changed record
    entity_type         VARCHAR(30),                    -- Human-readable type
    entity_identifier   VARCHAR(50),                    -- e.g., "KLAX", "RWY 09/27"

    -- Change Details
    change_type         change_type NOT NULL,
    field_name          VARCHAR(100),
    old_value           TEXT,
    new_value           TEXT,

    -- Context
    source              data_source NOT NULL,
    airac_cycle         VARCHAR(10),
    effective_date      DATE,
    nfdd_reference      VARCHAR(50),                    -- NFDD entry reference if applicable
    notam_reference     VARCHAR(30),                    -- NOTAM ID if applicable

    -- Pilot Impact
    operational_impact  operational_impact,
    flight_phase        flight_phase,

    -- Metadata
    recorded_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    recorded_by         VARCHAR(50) DEFAULT 'SYSTEM'    -- SYSTEM or username for manual changes
);

CREATE INDEX idx_history_entity ON change_history(entity_table, entity_id);
CREATE INDEX idx_history_date ON change_history(recorded_at);
CREATE INDEX idx_history_effective ON change_history(effective_date);
CREATE INDEX idx_history_source ON change_history(source);
CREATE INDEX idx_history_impact ON change_history(operational_impact);


-- ============================================================================
-- DATA SYNC TRACKING
-- ============================================================================

-- -------------------------------------------------
-- DATA_SYNC_LOG — Track all ingestion runs
-- -------------------------------------------------
CREATE TABLE data_sync_log (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    source              data_source NOT NULL,
    sync_type           VARCHAR(30) NOT NULL,           -- FULL_REFRESH, DAILY_INCREMENT, POLL
    airac_cycle         VARCHAR(10),
    source_date         DATE,                           -- Date of source data

    -- Execution
    started_at          TIMESTAMP WITH TIME ZONE NOT NULL,
    completed_at        TIMESTAMP WITH TIME ZONE,
    status              sync_status DEFAULT 'RUNNING',

    -- Results
    records_processed   INTEGER DEFAULT 0,
    records_inserted    INTEGER DEFAULT 0,
    records_updated     INTEGER DEFAULT 0,
    records_deleted     INTEGER DEFAULT 0,
    records_failed      INTEGER DEFAULT 0,
    conflicts_detected  INTEGER DEFAULT 0,

    -- Error Info
    error_message       TEXT,
    error_details       JSONB,

    -- n8n Reference
    n8n_workflow_id     VARCHAR(50),
    n8n_execution_id    VARCHAR(50)
);

CREATE INDEX idx_sync_source ON data_sync_log(source);
CREATE INDEX idx_sync_status ON data_sync_log(status);
CREATE INDEX idx_sync_date ON data_sync_log(started_at);


-- -------------------------------------------------
-- STAGING_ERRORS — Dead letter queue for failed records
-- -------------------------------------------------
CREATE TABLE staging_errors (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    source              data_source NOT NULL,
    sync_log_id         UUID REFERENCES data_sync_log(id),

    raw_data            TEXT NOT NULL,                  -- Original unparsed record
    error_message       TEXT NOT NULL,
    error_type          VARCHAR(50),                    -- PARSE_ERROR, VALIDATION_ERROR, DB_ERROR

    -- Retry
    retry_count         INTEGER DEFAULT 0,
    max_retries         INTEGER DEFAULT 3,
    next_retry_at       TIMESTAMP WITH TIME ZONE,
    is_resolved         BOOLEAN DEFAULT FALSE,

    -- Metadata
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_staging_errors_unresolved ON staging_errors(is_resolved) WHERE is_resolved = FALSE;


-- ============================================================================
-- PILOT NOTES — Generated cockpit briefs
-- ============================================================================

-- -------------------------------------------------
-- PILOT_NOTES — Daily/route-specific change briefs
-- -------------------------------------------------
CREATE TABLE pilot_notes (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Note Identity
    note_date           DATE NOT NULL,                  -- Date of the brief
    note_type           VARCHAR(30) NOT NULL,           -- DAILY_SUMMARY, ROUTE_BRIEF, ALERT
    airac_cycle         VARCHAR(10),

    -- Route Context (for route-specific notes)
    departure_airport_id UUID REFERENCES airports(id),
    destination_airport_id UUID REFERENCES airports(id),
    alternate_airport_ids UUID[],
    route_description   TEXT,                           -- Filed route string

    -- Content
    title               VARCHAR(200),                   -- e.g., "Airport Change Brief — 2026-02-02"
    summary_text        TEXT,                           -- Plain text version for ACARS
    summary_html        TEXT,                           -- HTML version for web/EFB
    summary_json        JSONB,                          -- Structured JSON for EFB apps

    -- Statistics
    total_items         INTEGER DEFAULT 0,
    critical_count      INTEGER DEFAULT 0,
    important_count     INTEGER DEFAULT 0,
    info_count          INTEGER DEFAULT 0,
    conflict_count      INTEGER DEFAULT 0,

    -- Delivery Status
    delivered_to_efb    BOOLEAN DEFAULT FALSE,
    delivered_to_acars  BOOLEAN DEFAULT FALSE,
    delivered_to_dispatch BOOLEAN DEFAULT FALSE,

    -- Metadata
    generated_at        TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    generated_by        VARCHAR(50) DEFAULT 'SYSTEM',
    superseded_by       UUID REFERENCES pilot_notes(id),
    is_current          BOOLEAN DEFAULT TRUE
);

CREATE INDEX idx_pilot_notes_date ON pilot_notes(note_date);
CREATE INDEX idx_pilot_notes_current ON pilot_notes(is_current) WHERE is_current = TRUE;
CREATE INDEX idx_pilot_notes_departure ON pilot_notes(departure_airport_id);
CREATE INDEX idx_pilot_notes_destination ON pilot_notes(destination_airport_id);


-- -------------------------------------------------
-- PILOT_NOTE_ITEMS — Individual change items within a note
-- -------------------------------------------------
CREATE TABLE pilot_note_items (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    pilot_note_id       UUID NOT NULL REFERENCES pilot_notes(id),

    -- Item Details
    sequence_number     INTEGER NOT NULL,               -- Order within the note
    airport_id          UUID REFERENCES airports(id),
    airport_icao        VARCHAR(4),
    airport_name        VARCHAR(200),

    -- Change Info
    change_tag          VARCHAR(20) NOT NULL,           -- [CLOSURE], [FREQUENCY], [NAVAID], etc.
    operational_impact  operational_impact NOT NULL,
    flight_phase        flight_phase,

    -- Content
    headline            VARCHAR(200) NOT NULL,          -- One-line summary
    detail_text         TEXT,                           -- Full detail
    source_reference    VARCHAR(100),                   -- e.g., "NOTAM 02/123", "NFDD 2026-02-01"
    effective_date      DATE,
    expiration_date     DATE,

    -- Pilot Action
    pilot_action        TEXT,                           -- What the pilot should do

    -- Conflict Flag
    is_conflicted       BOOLEAN DEFAULT FALSE,
    conflict_id         UUID REFERENCES data_conflicts(id),
    conflict_warning    TEXT,                           -- Warning text for pilot

    -- Source Tracking
    change_history_id   UUID REFERENCES change_history(id),
    notam_id            UUID REFERENCES notams(id),
    nfdd_change_id      UUID REFERENCES nfdd_daily_changes(id)
);

CREATE INDEX idx_note_items_note ON pilot_note_items(pilot_note_id);
CREATE INDEX idx_note_items_airport ON pilot_note_items(airport_id);
CREATE INDEX idx_note_items_impact ON pilot_note_items(operational_impact);
CREATE INDEX idx_note_items_conflict ON pilot_note_items(is_conflicted) WHERE is_conflicted = TRUE;


-- ============================================================================
-- IDENTIFIER MAPPING — Cross-reference FAA, ICAO, IATA codes
-- ============================================================================

CREATE TABLE airport_identifier_map (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    airport_id          UUID NOT NULL REFERENCES airports(id),

    faa_id              VARCHAR(4) NOT NULL,
    icao_code           VARCHAR(4),
    iata_code           VARCHAR(3),
    faa_site_number     VARCHAR(20),

    -- Verification
    is_verified         BOOLEAN DEFAULT TRUE,
    last_verified_date  DATE,

    CONSTRAINT uk_id_map_faa UNIQUE (faa_id),
    CONSTRAINT uk_id_map_icao UNIQUE (icao_code),
    CONSTRAINT uk_id_map_iata UNIQUE (iata_code)
);

CREATE INDEX idx_id_map_airport ON airport_identifier_map(airport_id);


-- ============================================================================
-- VIEWS — Useful queries for the application
-- ============================================================================

-- Active NOTAMs with airport info
CREATE OR REPLACE VIEW v_active_notams AS
SELECT
    n.*,
    a.faa_id,
    a.icao_code,
    a.name AS airport_name,
    a.city,
    a.state
FROM notams n
LEFT JOIN airports a ON n.airport_id = a.id
WHERE n.status = 'ACTIVE'
  AND (n.effective_end IS NULL OR n.effective_end > NOW());

-- Open conflicts requiring attention
CREATE OR REPLACE VIEW v_open_conflicts AS
SELECT
    dc.*,
    a.icao_code,
    a.name AS airport_name
FROM data_conflicts dc
LEFT JOIN airports a ON dc.airport_id = a.id
WHERE dc.status IN ('OPEN', 'IN_REVIEW')
ORDER BY
    CASE dc.severity
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    dc.detected_at DESC;

-- Today's changes with pilot impact
CREATE OR REPLACE VIEW v_todays_changes AS
SELECT
    ch.*,
    a.faa_id,
    a.icao_code,
    a.name AS airport_name
FROM change_history ch
LEFT JOIN airports a ON ch.entity_id = a.id AND ch.entity_table = 'airports'
WHERE ch.recorded_at::date = CURRENT_DATE
ORDER BY
    CASE ch.operational_impact
        WHEN 'CRITICAL' THEN 1
        WHEN 'SIGNIFICANT' THEN 2
        WHEN 'MODERATE' THEN 3
        WHEN 'MINOR' THEN 4
    END;

-- Latest sync status per source
CREATE OR REPLACE VIEW v_sync_health AS
SELECT DISTINCT ON (source)
    source,
    sync_type,
    started_at,
    completed_at,
    status,
    records_processed,
    records_failed,
    conflicts_detected,
    error_message
FROM data_sync_log
ORDER BY source, started_at DESC;

-- Airports with active conflicts (for dashboard)
CREATE OR REPLACE VIEW v_airports_with_conflicts AS
SELECT
    a.faa_id,
    a.icao_code,
    a.name,
    a.city,
    a.state,
    COUNT(dc.id) AS open_conflict_count,
    MAX(dc.severity::text) AS highest_severity,
    ARRAY_AGG(DISTINCT dc.conflict_type::text) AS conflict_types
FROM airports a
JOIN data_conflicts dc ON dc.airport_id = a.id
WHERE dc.status IN ('OPEN', 'IN_REVIEW')
GROUP BY a.id, a.faa_id, a.icao_code, a.name, a.city, a.state
ORDER BY open_conflict_count DESC;


-- ============================================================================
-- VIEWS — Google Maps Dashboard API Support
-- ============================================================================

-- Airports with active changes (for map markers) — returns GeoJSON-ready data
-- Used by: GET /api/airports/with-changes
CREATE OR REPLACE VIEW v_map_airports_with_changes AS
SELECT
    a.id,
    a.faa_id,
    a.icao_code,
    a.iata_code,
    a.name,
    a.city,
    a.state,
    a.latitude,
    a.longitude,
    ST_AsGeoJSON(a.geom)::jsonb AS geojson,
    a.elevation_msl_ft,

    -- Change counts for marker color coding
    COUNT(ch.id) FILTER (WHERE ch.operational_impact = 'CRITICAL') AS critical_count,
    COUNT(ch.id) FILTER (WHERE ch.operational_impact = 'SIGNIFICANT') AS important_count,
    COUNT(ch.id) FILTER (WHERE ch.operational_impact IN ('MODERATE', 'MINOR')) AS info_count,

    -- Conflict counts for warning overlay
    COUNT(dc.id) FILTER (WHERE dc.status IN ('OPEN', 'IN_REVIEW')) AS open_conflict_count,

    -- Active NOTAM count
    COUNT(DISTINCT n.id) AS active_notam_count,

    -- Highest severity determines marker color
    CASE
        WHEN COUNT(ch.id) FILTER (WHERE ch.operational_impact = 'CRITICAL') > 0 THEN 'CRITICAL'
        WHEN COUNT(dc.id) FILTER (WHERE dc.status IN ('OPEN', 'IN_REVIEW')
            AND dc.severity IN ('CRITICAL', 'HIGH')) > 0 THEN 'CONFLICT'
        WHEN COUNT(ch.id) FILTER (WHERE ch.operational_impact = 'SIGNIFICANT') > 0 THEN 'IMPORTANT'
        WHEN COUNT(ch.id) > 0 THEN 'INFORMATIONAL'
        ELSE 'NONE'
    END AS marker_severity

FROM airports a
LEFT JOIN change_history ch
    ON ch.entity_id = a.id
    AND ch.entity_table = 'airports'
    AND ch.recorded_at::date = CURRENT_DATE
LEFT JOIN data_conflicts dc
    ON dc.airport_id = a.id
    AND dc.status IN ('OPEN', 'IN_REVIEW')
LEFT JOIN notams n
    ON n.airport_id = a.id
    AND n.status = 'ACTIVE'
    AND (n.effective_end IS NULL OR n.effective_end > NOW())
WHERE a.is_active = TRUE
GROUP BY a.id, a.faa_id, a.icao_code, a.iata_code, a.name,
         a.city, a.state, a.latitude, a.longitude, a.geom, a.elevation_msl_ft
HAVING COUNT(ch.id) > 0 OR COUNT(dc.id) > 0 OR COUNT(n.id) > 0;


-- Full change detail for a single airport (click marker on map)
-- Used by: GET /api/airports/{icao}/changes
CREATE OR REPLACE VIEW v_airport_change_detail AS
SELECT
    a.id AS airport_id,
    a.icao_code,
    a.faa_id,
    a.name AS airport_name,
    a.latitude,
    a.longitude,
    ch.id AS change_id,
    ch.entity_type,
    ch.change_type,
    ch.field_name,
    ch.old_value,
    ch.new_value,
    ch.source,
    ch.effective_date,
    ch.operational_impact,
    ch.flight_phase,
    ch.recorded_at
FROM airports a
JOIN change_history ch ON ch.entity_id = a.id AND ch.entity_table = 'airports'
WHERE a.is_active = TRUE
ORDER BY
    CASE ch.operational_impact
        WHEN 'CRITICAL' THEN 1
        WHEN 'SIGNIFICANT' THEN 2
        WHEN 'MODERATE' THEN 3
        WHEN 'MINOR' THEN 4
    END,
    ch.recorded_at DESC;


-- Active TFRs as GeoJSON for map overlay layer
-- Used by: GET /api/tfrs/active
CREATE OR REPLACE VIEW v_active_tfrs_geojson AS
SELECT
    t.id,
    t.notam_id,
    t.tfr_type,
    t.description,
    t.center_latitude,
    t.center_longitude,
    t.radius_nm,
    t.floor_ft_msl,
    t.ceiling_ft_msl,
    t.effective_start,
    t.effective_end,
    t.schedule,
    ST_AsGeoJSON(t.boundary_geom)::jsonb AS boundary_geojson,
    ST_AsGeoJSON(t.center_geom)::jsonb AS center_geojson
FROM tfrs t
WHERE t.is_active = TRUE
  AND (t.effective_end IS NULL OR t.effective_end > NOW());


-- Recent obstacles for map overlay (last 7 days)
-- Used by: GET /api/obstacles/recent
CREATE OR REPLACE VIEW v_recent_obstacles AS
SELECT
    o.id,
    o.oas_number,
    o.latitude,
    o.longitude,
    ST_AsGeoJSON(o.geom)::jsonb AS geojson,
    o.obstacle_type,
    o.height_agl_ft,
    o.elevation_amsl_ft,
    o.lighting,
    o.marking,
    o.status,
    oc.change_type,
    oc.change_date,
    oc.operational_impact,
    oc.affects_departure_procedure,
    oc.affects_approach_procedure,
    oc.affected_airports,
    na.faa_id AS nearest_airport_faa_id,
    na.icao_code AS nearest_airport_icao,
    o.distance_from_airport_nm
FROM obstacles o
LEFT JOIN obstacle_changes oc ON oc.obstacle_id = o.id
    AND oc.change_date >= CURRENT_DATE - INTERVAL '7 days'
LEFT JOIN airports na ON na.id = o.nearest_airport_id
WHERE o.is_active = TRUE
  AND oc.id IS NOT NULL
ORDER BY oc.change_date DESC, o.height_agl_ft DESC;


-- Route corridor query helper: airports within a buffered route line
-- This is a function, not a view, because it takes route parameters
-- Used by: POST /api/routes/filter
CREATE OR REPLACE FUNCTION fn_airports_in_route_corridor(
    dep_icao VARCHAR(4),
    arr_icao VARCHAR(4),
    corridor_nm DOUBLE PRECISION DEFAULT 100.0
)
RETURNS TABLE (
    airport_id UUID,
    faa_id VARCHAR(4),
    icao_code VARCHAR(4),
    name VARCHAR(200),
    city VARCHAR(100),
    state VARCHAR(2),
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    geojson JSONB,
    distance_from_route_nm DOUBLE PRECISION
) AS $$
DECLARE
    corridor_meters DOUBLE PRECISION;
    route_line GEOMETRY;
BEGIN
    -- Convert nautical miles to meters (1 nm = 1852 m)
    corridor_meters := corridor_nm * 1852.0;

    -- Build great circle line between departure and arrival
    SELECT ST_MakeLine(dep.geom, arr.geom) INTO route_line
    FROM airports dep, airports arr
    WHERE dep.icao_code = dep_icao AND arr.icao_code = arr_icao;

    IF route_line IS NULL THEN
        RAISE EXCEPTION 'Could not find airports: % or %', dep_icao, arr_icao;
    END IF;

    -- Return airports within the corridor buffer
    RETURN QUERY
    SELECT
        a.id,
        a.faa_id,
        a.icao_code,
        a.name,
        a.city,
        a.state,
        a.latitude,
        a.longitude,
        ST_AsGeoJSON(a.geom)::jsonb,
        -- Distance from route line in nautical miles
        ROUND((ST_Distance(a.geom::geography, route_line::geography) / 1852.0)::numeric, 1)::DOUBLE PRECISION
    FROM airports a
    WHERE a.is_active = TRUE
      AND ST_DWithin(
          a.geom::geography,
          route_line::geography,
          corridor_meters
      )
    ORDER BY ST_Distance(a.geom::geography, route_line::geography);
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION fn_airports_in_route_corridor IS
    'Returns all active airports within a corridor (default 100nm) of the great circle route between two airports. Used by the dashboard route filtering feature.';


-- Route corridor: TFRs intersecting the route
CREATE OR REPLACE FUNCTION fn_tfrs_on_route(
    dep_icao VARCHAR(4),
    arr_icao VARCHAR(4),
    corridor_nm DOUBLE PRECISION DEFAULT 100.0
)
RETURNS TABLE (
    tfr_id UUID,
    notam_id VARCHAR(30),
    tfr_type VARCHAR(30),
    description TEXT,
    floor_ft_msl INTEGER,
    ceiling_ft_msl INTEGER,
    effective_start TIMESTAMP WITH TIME ZONE,
    effective_end TIMESTAMP WITH TIME ZONE,
    boundary_geojson JSONB
) AS $$
DECLARE
    corridor_meters DOUBLE PRECISION;
    route_line GEOMETRY;
    route_buffer GEOMETRY;
BEGIN
    corridor_meters := corridor_nm * 1852.0;

    SELECT ST_MakeLine(dep.geom, arr.geom) INTO route_line
    FROM airports dep, airports arr
    WHERE dep.icao_code = dep_icao AND arr.icao_code = arr_icao;

    route_buffer := ST_Buffer(route_line::geography, corridor_meters)::geometry;

    RETURN QUERY
    SELECT
        t.id,
        t.notam_id,
        t.tfr_type,
        t.description,
        t.floor_ft_msl,
        t.ceiling_ft_msl,
        t.effective_start,
        t.effective_end,
        ST_AsGeoJSON(t.boundary_geom)::jsonb
    FROM tfrs t
    WHERE t.is_active = TRUE
      AND (t.effective_end IS NULL OR t.effective_end > NOW())
      AND ST_Intersects(t.boundary_geom, route_buffer);
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION fn_tfrs_on_route IS
    'Returns all active TFRs whose boundaries intersect the route corridor between two airports.';


-- ============================================================================
-- COMMENTS — Table documentation
-- ============================================================================

COMMENT ON TABLE airports IS 'Master airport table — baseline from NASR subscription, updated daily via NFDD';
COMMENT ON TABLE runways IS 'Physical runway data — length, width, surface, weight bearing';
COMMENT ON TABLE runway_ends IS 'Each end of a runway — lighting, approach aids, displaced threshold';
COMMENT ON TABLE frequencies IS 'Communication frequencies — ATIS, Tower, Ground, Approach, etc.';
COMMENT ON TABLE navaids IS 'Navigation aids — VOR, NDB, ILS components with position and frequency';
COMMENT ON TABLE airport_remarks IS 'Important operational notes from Chart Supplement and NASR';
COMMENT ON TABLE airport_services IS 'Airport services — fuel, repair, customs, oxygen';
COMMENT ON TABLE weather_stations IS 'ASOS/AWOS weather stations at or near airports';
COMMENT ON TABLE procedures IS 'Instrument flight procedures — SIDs, STARs, approaches from CIFP';
COMMENT ON TABLE procedure_changes IS 'Track procedure changes between AIRAC cycles';
COMMENT ON TABLE airspace_boundaries IS 'Airspace classification boundaries with PostGIS geometry';
COMMENT ON TABLE obstacles IS 'Obstacles from Daily DOF — towers, cranes, buildings near airports';
COMMENT ON TABLE obstacle_changes IS 'Track daily obstacle additions, modifications, removals';
COMMENT ON TABLE notams IS 'NOTAMs — real-time notices parsed and categorized for pilots';
COMMENT ON TABLE airport_status_events IS 'Real-time airport delays and closures from ASWS API';
COMMENT ON TABLE tfrs IS 'Temporary Flight Restrictions with spatial boundaries';
COMMENT ON TABLE nfdd_daily_changes IS 'Parsed entries from daily NFDD publication';
COMMENT ON TABLE data_conflicts IS 'Detected conflicts between FAA data sources — requires manual resolution';
COMMENT ON TABLE change_history IS 'Complete audit trail of all data changes with before/after values';
COMMENT ON TABLE data_sync_log IS 'Log of all data ingestion runs with success/failure metrics';
COMMENT ON TABLE staging_errors IS 'Dead letter queue for records that failed to parse or import';
COMMENT ON TABLE pilot_notes IS 'Generated pilot briefs — daily summaries and route-specific notes';
COMMENT ON TABLE pilot_note_items IS 'Individual change items within a pilot note, ordered by severity';
COMMENT ON TABLE airport_identifier_map IS 'Cross-reference FAA, ICAO, IATA airport codes';
