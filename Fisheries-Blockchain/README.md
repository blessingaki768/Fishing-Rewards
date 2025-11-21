# Sustainable Marine Fisheries Certification System Contract

## Overview

A blockchain-based smart contract system for managing commercial fishing operations, enforcing sustainable practices, and tracking compliance with marine resource regulations. This contract provides transparent record-keeping for fishing activities, certifications, quota management, and reward distribution for sustainable fishing practices.

## Features

- Fisher registration and profile management
- Sustainability certification issuance and tracking
- Fishing activity logging with geolocation data
- Species quota management and enforcement
- Fishing gear approval and environmental impact tracking
- Reward calculation for sustainable practices
- Certification revocation for compliance violations

## Contract Architecture

### Data Structures

**Fisher Profiles**
Stores comprehensive information about registered commercial fishers including vessel details, license numbers, catch history, and sustainability scores.

**Certifications**
Maintains records of all issued sustainability certifications with expiration tracking and validity status.

**Activity Records**
Logs all fishing trips with species caught, location coordinates, gear used, and sustainability ratings.

**Species Quotas**
Defines annual catch limits, seasonal restrictions, and minimum size requirements for each fish species.

**Fishing Gear**
Tracks approved fishing equipment with sustainability ratings and environmental impact scores.

## Constants and Configuration

### Certification Settings
- Minimum certification score: 70
- Maximum sustainability score: 100
- Certification validity period: 365 blocks
- Reward multiplier: 10

### Geographic Boundaries
- Latitude range: -90 to 90 degrees
- Longitude range: -180 to 180 degrees

### Operational Limits
- Maximum annual quota: 1,000,000 units
- Maximum catch per trip: 10,000 units
- Maximum environmental impact score: 100

## Public Functions

### Fisher Management

**register-fisher**
```clarity
(register-fisher (name (string-ascii 50)) 
                 (vessel (string-ascii 50)) 
                 (license (string-ascii 20)))
```
Registers a new fisher with vessel and licensing information. Creates an active profile with initial sustainability metrics.

**Parameters:**
- name: Fisher's full name
- vessel: Name of fishing vessel
- license: License identification number

**Returns:** Principal address of registered fisher

### Certification Operations

**issue-certification**
```clarity
(issue-certification (fisher principal) 
                     (cert-category (string-ascii 30)) 
                     (cert-score uint))
```
Issues a sustainability certification to a qualifying fisher. Requires contract owner authorization.

**Parameters:**
- fisher: Principal address of the fisher
- cert-category: Type of certification being issued
- cert-score: Sustainability score (minimum 70)

**Returns:** Unique certification ID

**revoke-certification**
```clarity
(revoke-certification (cert-number uint))
```
Revokes a certification for compliance violations. Requires contract owner authorization.

**Parameters:**
- cert-number: ID of certification to revoke

### Activity Logging

**log-fishing-trip**
```clarity
(log-fishing-trip (species (string-ascii 30))
                  (amount uint)
                  (lat int)
                  (lon int)
                  (gear (string-ascii 30)))
```
Records a fishing trip with catch details, location data, and equipment used. Validates against quotas and approved gear.

**Parameters:**
- species: Fish species caught
- amount: Catch quantity (1-10,000 units)
- lat: Latitude coordinate (-90 to 90)
- lon: Longitude coordinate (-180 to 180)
- gear: Type of fishing equipment used

**Returns:** Unique activity record ID

### Quota Management

**set-species-quota**
```clarity
(set-species-quota (species (string-ascii 30))
                   (quota uint)
                   (season-start uint)
                   (season-end uint)
                   (min-size uint))
```
Defines catch limits and fishing seasons for a species. Requires contract owner authorization.

**Parameters:**
- species: Fish species name
- quota: Annual catch limit
- season-start: Block height when season begins
- season-end: Block height when season ends
- min-size: Minimum legal size in centimeters

### Equipment Approval

**approve-gear**
```clarity
(approve-gear (equipment (string-ascii 30))
              (rating uint)
              (impact uint))
```
Approves fishing equipment with sustainability ratings. Requires contract owner authorization.

**Parameters:**
- equipment: Name of fishing gear
- rating: Sustainability rating (70-100)
- impact: Environmental impact score (0-100)

### Rewards

**calculate-reward**
```clarity
(calculate-reward (fisher principal))
```
Calculates reward amount based on catch volume and sustainability performance.

**Parameters:**
- fisher: Principal address of fisher

**Returns:** Calculated reward amount

## Read-Only Functions

**get-fisher-info**
Retrieves complete profile information for a registered fisher.

**get-certification-info**
Retrieves details of a specific certification by ID.

**get-activity-info**
Retrieves fishing activity record by ID.

**get-quota-info**
Retrieves quota and seasonal data for a species.

**get-gear-info**
Retrieves approval status and ratings for fishing equipment.

**has-valid-certification**
Checks if a fisher has any valid active certifications.

**check-certification**
Validates a specific certification for a fisher.

**get-system-stats**
Retrieves comprehensive system-wide statistics including registered fishers, total rewards, and next ID counters.

## Error Codes

### Authorization Errors
- ERR-UNAUTHORIZED-ACCESS (100): Caller lacks required permissions
- ERR-FISHER-NOT-FOUND (101): Fisher profile does not exist
- ERR-FISHER-ALREADY-REGISTERED (102): Fisher already has an active profile
- ERR-CERTIFICATION-NOT-FOUND (106): Certification ID does not exist
- ERR-CERTIFICATION-EXPIRED (107): Certification has expired

### Validation Errors
- ERR-INVALID-COORDINATES (103): Location coordinates out of range
- ERR-INVALID-CATCH-AMOUNT (104): Catch amount invalid or exceeds limits
- ERR-INVALID-SPECIES-NAME (111): Species name is empty or invalid
- ERR-INVALID-DATA (114): General data validation failure

### Business Rule Errors
- ERR-QUOTA-EXCEEDED (105): Catch would exceed species quota
- ERR-INSUFFICIENT-SUSTAINABILITY-SCORE (108): Score below minimum threshold
- ERR-REWARD-CALCULATION-FAILED (109): Unable to calculate reward
- ERR-TRANSFER-FAILED (110): Token transfer operation failed
- ERR-SEASON-CLOSED (112): Fishing outside permitted season
- ERR-EQUIPMENT-NOT-APPROVED (113): Gear not approved for use

## Usage Examples

### Registering a Fisher
```clarity
(contract-call? .fisheries-cert register-fisher 
    "John Smith" 
    "Ocean Harvester" 
    "FL-2024-12345")
```

### Logging a Fishing Trip
```clarity
(contract-call? .fisheries-cert log-fishing-trip 
    "tuna" 
    u500 
    25 
    -80 
    "longline")
```

### Setting a Species Quota
```clarity
(contract-call? .fisheries-cert set-species-quota 
    "tuna" 
    u50000 
    u1000 
    u2000 
    u40)
```