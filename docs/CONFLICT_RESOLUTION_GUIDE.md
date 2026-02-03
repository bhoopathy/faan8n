# Conflict Detection & Resolution Guide
## FAA Airport Data — Manual Fix Procedures

**Version:** 1.0
**Last Updated:** 2026-02-02
**Audience:** Data administrators responsible for resolving data conflicts

---

## 1. OVERVIEW

When multiple FAA data sources report conflicting information for the same airport/entity, the system flags these as **data conflicts**. Conflicted data is **blocked from pilot notes** (for CRITICAL/HIGH severity) until manually resolved.

This guide covers:
- How to identify conflicts
- How to investigate root cause
- How to resolve each conflict type
- Escalation procedures

---

## 2. CONFLICT TYPES — IDENTIFICATION & FIX PROCEDURES

### ⚠ TYPE 1: VALUE MISMATCH

**What it looks like:**
```
CONFLICT: KJFK RWY 13R length
  NFDD (2026-02-01): 14511 ft
  NASR (Cycle 2601):  14572 ft
  Severity: CRITICAL
```

**Why it happens:**
- NFDD published a change but NASR baseline hasn't been updated yet (next cycle)
- Data entry error in one source
- NFDD change applies to a future effective date not yet in NASR

**Investigation steps:**
1. Open the NFDD daily digest for the referenced date — read the raw text entry
2. Open eNASR Browser (`https://enasr.faa.gov/`) — look up the airport and field
3. Check if NFDD entry has an effective date in the future
4. Check the previous NASR cycle — was the old value different?
5. If NFDD effective date is before current cycle effective date → NFDD is authoritative
6. If NFDD effective date matches next cycle → change is pre-published, NASR will catch up

**Resolution options:**
| Action | When to use |
|--------|------------|
| **Accept NFDD value** | NFDD effective date has passed, change is current |
| **Accept NASR value** | NFDD entry appears erroneous or references future date |
| **Defer** | NFDD effective date is in the future — wait for NASR cycle update |
| **Escalate** | Cannot determine correct value — contact FAA AIS |

---

### ⚠ TYPE 2: TEMPORAL OVERLAP

**What it looks like:**
```
CONFLICT: KSFO RWY 28L operational status
  NOTAM A (02/100): RWY 28L CLOSED 0800-1600 DAILY TIL FEB 15
  NOTAM B (02/150): RWY 28L AVBL FOR EMERGENCY USE ONLY
  Time overlap: Both active during 0800-1600 window
  Severity: HIGH
```

**Why it happens:**
- FAA issued a clarifying NOTAM but didn't cancel the original
- Different NOTAM offices issued conflicting notices
- One NOTAM is a refinement of the other

**Investigation steps:**
1. Read both NOTAM texts carefully — is NOTAM B a refinement of NOTAM A?
2. Check NOTAM issuance dates — newer NOTAM usually takes precedence
3. Check if either NOTAM has a "REPLACED BY" or "SEE ALSO" reference
4. Check NOTAM types — FDC NOTAMs supersede D NOTAMs
5. Contact the issuing facility if ambiguous

**Resolution options:**
| Action | When to use |
|--------|------------|
| **Accept newer NOTAM** | Newer NOTAM clearly refines or replaces older |
| **Accept both (annotated)** | Both are valid — runway closed but available for emergencies |
| **Mark one cancelled** | Older NOTAM should have been cancelled |
| **Escalate** | Cannot determine — contact issuing facility |

**Pilot note guidance:** When both NOTAMs are valid, combine into single note:
```
RWY 28L CLOSED 0800-1600 DAILY TIL FEB 15 (AVBL EMERGENCY USE ONLY)
```

---

### ⚠ TYPE 3: SOURCE DESYNCHRONIZATION

**What it looks like:**
```
CONFLICT: KDEN ILS RWY 34R frequency
  Active NOTAM (01/890): ILS RWY 34R 110.300 MHz U/S
  NASR Cycle 2601:        ILS RWY 34R freq = 110.500 MHz
  NOTAM references freq from previous cycle (2513)
  Severity: MEDIUM
```

**Why it happens:**
- NOTAM was issued before AIRAC cycle changeover
- NOTAM text references old-cycle data that has since been updated
- The ILS frequency actually changed with the new cycle, making the NOTAM potentially stale

**Investigation steps:**
1. Verify the AIRAC changeover date — was the NOTAM issued before?
2. Check the previous NASR cycle — did the frequency match the NOTAM's referenced value?
3. Check if a replacement NOTAM was issued post-cycle-change
4. Determine: Is the navaid actually unserviceable (regardless of frequency)?

**Resolution options:**
| Action | When to use |
|--------|------------|
| **Accept NASR frequency, keep NOTAM outage** | NOTAM outage is still valid, just references old freq |
| **Mark NOTAM stale** | NOTAM only applied to old-cycle configuration |
| **Defer** | Wait for FAA to issue updated NOTAM with correct frequency |
| **Escalate** | Unclear if outage applies to new-cycle configuration |

**Special rule:** Within 3 days after AIRAC effective date, all Source Desync conflicts should be reviewed as priority — many will self-resolve as NOTAMs are updated.

---

### ⚠ TYPE 4: PROCEDURE vs OBSTACLE CONFLICT

**What it looks like:**
```
CONFLICT: New obstacle may affect departure procedure
  New obstacle: Crane at 33.9421N / 118.4012W, 350ft AGL (442ft AMSL)
  Airport: KLAX (1.8nm from RWY 25L departure end)
  ODP RWY 25L: Assumes max obstacle 280ft AGL in this sector
  Required climb gradient: Currently 200 ft/nm, may need 245 ft/nm
  Severity: CRITICAL
```

**Why it happens:**
- New construction (crane, tower, building) erected near airport
- Daily DOF reports it before procedure designers can evaluate impact
- Obstacle may or may not actually penetrate the departure procedure clearance surface

**Investigation steps:**
1. Verify obstacle position and height from Daily DOF
2. Calculate distance and bearing from runway departure end
3. Check the published ODP/SID climb gradient requirements
4. Determine if obstacle penetrates the 40:1 OCS (Obstacle Clearance Surface) for standard departures or the procedure-specific surface
5. Check if a NOTAM has been issued for increased climb gradient
6. This requires instrument procedure design knowledge

**Resolution options:**
| Action | When to use |
|--------|------------|
| **Confirm penetration → CRITICAL alert** | Obstacle demonstrably penetrates OCS, pilots need higher climb gradient |
| **No penetration → Clear conflict** | Obstacle is outside the OCS after proper calculation |
| **Unknown → Defer with warning** | Cannot calculate — include cautionary note for pilots |
| **Escalate** | Contact FAA Flight Procedures office for evaluation |

**Pilot note when confirmed:**
```
⚠ KLAX — [OBSTACLE] New crane 350ft AGL 1.8nm from RWY 25L dep end
Existing ODP may not account for this obstacle.
CAUTION: Verify departure procedure. Higher climb gradient may be needed.
```

---

### ⚠ TYPE 5: FREQUENCY COLLISION

**What it looks like:**
```
CONFLICT: Potential frequency interference
  Airport A (KBUR) Tower: 125.500 MHz (newly changed via NFDD)
  Airport B (KVNY) Approach: 125.500 MHz (existing)
  Distance between airports: 8.2nm
  Severity: MEDIUM
```

**Why it happens:**
- FAA frequency management assigned the same frequency to nearby facilities
- This may be intentional (different altitudes, sectors, or operational hours)
- Or it could be an error

**Investigation steps:**
1. Check if both frequencies operate simultaneously (same hours?)
2. Check if they operate in different altitude bands
3. Check sector assignments — do they cover different geographic areas?
4. Check if one is planned for future change
5. In many cases, nearby airports sharing frequencies is intentional when sectors don't overlap

**Resolution options:**
| Action | When to use |
|--------|------------|
| **Clear — intentional sharing** | Frequencies are on different services/sectors/altitudes |
| **Flag for awareness** | Frequencies could cause confusion, but technically valid |
| **Escalate** | Appears to be an error — contact FAA frequency management |

**Note:** Frequency collisions are often false positives. Most can be cleared after verification.

---

### ⚠ TYPE 6: IDENTIFIER MISMATCH

**What it looks like:**
```
CONFLICT: Cannot map identifier
  NFDD references facility "W43"
  No matching entry in airport_identifier_map
  Cannot associate change with any airport in database
  Severity: LOW
```

**Why it happens:**
- New airport added that isn't yet in the identifier mapping table
- FAA uses a different identifier format than expected
- Identifier was recently changed
- Heliport, seaplane base, or private strip with non-standard code

**Investigation steps:**
1. Search eNASR for the identifier
2. Check if it's a new facility (recently activated)
3. Check if identifier format is non-standard (some small airports use alphanumeric)
4. Search AIS Open Data portal

**Resolution options:**
| Action | When to use |
|--------|------------|
| **Add to mapping table** | Found the facility — add FAA/ICAO/IATA mapping |
| **Create new airport record** | New facility not yet in database |
| **Mark as invalid** | Identifier appears to be an error in NFDD |

---

## 3. RESOLUTION WORKFLOW (Step-by-Step)

```
Step 1: Open Conflict Dashboard
        → Filter: Status = OPEN, Sort by Severity (CRITICAL first)

Step 2: Select a conflict
        → Review side-by-side values
        → Click source links to view original FAA documents

Step 3: Investigate using procedures in Section 2 above

Step 4: Choose resolution:
        ┌─────────────────────────────────────────────┐
        │  [Accept Source A]  [Accept Source B]         │
        │  [Enter Corrected Value]                      │
        │  [Defer]  [Escalate to FAA]                  │
        │                                               │
        │  Resolution Notes: ________________________  │
        │  _________________________________________   │
        └─────────────────────────────────────────────┘

Step 5: Submit resolution
        → Production data updated automatically
        → change_history records the correction
        → If CRITICAL/HIGH: new pilot note generated immediately

Step 6: Verify
        → Check that pilot notes updated correctly
        → Confirm no downstream conflicts created
```

---

## 4. ESCALATION CONTACTS

| Issue | Contact | Method |
|-------|---------|--------|
| NASR data discrepancy | FAA AIS (Aeronautical Information Services) | AeroNav product inquiry |
| NOTAM conflict | Issuing NOTAM facility | Phone or via FSS |
| Procedure vs obstacle | FAA Flight Procedures Office | Through regional FSDO |
| Frequency collision | FAA Spectrum Management | Through regional office |
| General data quality | FAA AeroNav Products | online inquiry form |

**FAA AeroNav Inquiry:**
`https://www.faa.gov/air_traffic/flight_info/aeronav/aero_data/`
→ Look for "Contact" or "Report an Error" links

---

## 5. CONFLICT METRICS & SLA

| Severity | Resolution SLA | Pilot Note Action |
|----------|---------------|-------------------|
| CRITICAL | Within 1 hour | Blocked until resolved, alert sent |
| HIGH | Within 4 hours | Included with ⚠ warning |
| MEDIUM | Within 24 hours | Included with info note |
| LOW | Within 72 hours (batch) | No pilot impact |

**Daily targets:**
- Zero CRITICAL conflicts open for >1 hour
- Zero HIGH conflicts open for >4 hours
- <5 MEDIUM conflicts open at end of day
- All LOW conflicts reviewed within weekly batch
