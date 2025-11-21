;; Sustainable Marine Fisheries Certification System Contract
;; This contract manages a comprehensive fisheries certification program that tracks fishing operations,
;; enforces catch quotas, validates sustainable practices, and distributes rewards to compliant fishers.
;; It provides transparency in marine resource management through blockchain-based record keeping.

;; The principal address authorized to manage system regulations and certifications
(define-constant contract-owner tx-sender)

;; Error codes for authorization and entity existence validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-FISHER-NOT-FOUND (err u101))
(define-constant ERR-FISHER-ALREADY-REGISTERED (err u102))
(define-constant ERR-CERTIFICATION-NOT-FOUND (err u106))
(define-constant ERR-CERTIFICATION-EXPIRED (err u107))

;; Error codes for input parameter validation
(define-constant ERR-INVALID-COORDINATES (err u103))
(define-constant ERR-INVALID-CATCH-AMOUNT (err u104))
(define-constant ERR-INVALID-SPECIES-NAME (err u111))
(define-constant ERR-INVALID-DATA (err u114))

;; Error codes for business rule enforcement
(define-constant ERR-QUOTA-EXCEEDED (err u105))
(define-constant ERR-INSUFFICIENT-SUSTAINABILITY-SCORE (err u108))
(define-constant ERR-REWARD-CALCULATION-FAILED (err u109))
(define-constant ERR-TRANSFER-FAILED (err u110))
(define-constant ERR-SEASON-CLOSED (err u112))
(define-constant ERR-EQUIPMENT-NOT-APPROVED (err u113))

;; Certification and scoring configuration values
(define-constant min-certification-score u70)
(define-constant max-sustainability-score u100)
(define-constant certification-validity-days u365)
(define-constant reward-multiplier u10)

;; Geographic coordinate boundaries for valid fishing zones
(define-constant max-latitude 90)
(define-constant min-latitude -90)
(define-constant max-longitude 180)
(define-constant min-longitude -180)

;; Operational constraints for catches and environmental impact
(define-constant max-annual-quota u1000000)
(define-constant max-catch-per-trip u10000)
(define-constant max-impact-score u100)

;; Stores detailed profiles for registered commercial fishers
(define-map fisher-profiles
    { fisher-id: principal }
    {
        full-name: (string-ascii 50),
        vessel-name: (string-ascii 50),
        license-number: (string-ascii 20),
        registration-height: uint,
        is-active: bool,
        total-catch: uint,
        sustainability-score: uint,
        last-update-height: uint
    }
)

;; Maintains records of all issued sustainability certifications
(define-map certifications
    { cert-id: uint }
    {
        fisher-id: principal,
        issued-at-height: uint,
        expires-at-height: uint,
        cert-type: (string-ascii 30),
        score: uint,
        issuer: principal,
        is-valid: bool
    }
)

;; Logs all fishing activities for compliance monitoring and reporting
(define-map activity-records
    { record-id: uint }
    {
        fisher-id: principal,
        timestamp-height: uint,
        species: (string-ascii 30),
        catch-amount: uint,
        latitude: int,
        longitude: int,
        gear-type: (string-ascii 30),
        sustainability-rating: uint
    }
)

;; Defines quotas and seasonal restrictions for each fish species
(define-map species-quotas
    { species-name: (string-ascii 30) }
    {
        annual-quota: uint,
        quota-used: uint,
        season-start-height: uint,
        season-end-height: uint,
        min-size-cm: uint
    }
)

;; Tracks approved fishing equipment with environmental ratings
(define-map fishing-gear
    { gear-name: (string-ascii 30) }
    {
        sustainability-rating: uint,
        is-approved: bool,
        environmental-impact: uint
    }
)

;; Counter for generating unique certification identifiers
(define-data-var next-cert-id uint u1)

;; Counter for generating unique activity record identifiers
(define-data-var next-record-id uint u1)

;; Tracks total number of registered fishers in the system
(define-data-var fisher-count uint u0)

;; Accumulates total rewards distributed to sustainable fishers
(define-data-var total-rewards uint u0)

;; Validates that a standard text field contains meaningful data
(define-private (is-valid-text (text (string-ascii 50)))
    (> (len text) u0)
)

;; Validates that a short text field is not empty
(define-private (is-valid-short-text (text (string-ascii 30)))
    (> (len text) u0)
)

;; Validates that a license number is properly formatted
(define-private (is-valid-license (license (string-ascii 20)))
    (> (len license) u0)
)

;; Validates that a principal address is not the burn address
(define-private (is-valid-principal (address principal))
    (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Validates that a sustainability score meets minimum requirements
(define-private (is-valid-score (score uint))
    (and (>= score min-certification-score) (<= score max-sustainability-score))
)

;; Validates that a quota amount is within acceptable limits
(define-private (is-valid-quota (amount uint))
    (and (> amount u0) (<= amount max-annual-quota))
)

;; Validates that a catch amount is positive and within limits
(define-private (is-valid-catch (amount uint))
    (and (> amount u0) (<= amount max-catch-per-trip))
)

;; Validates that an environmental impact score is within range
(define-private (is-valid-impact (score uint))
    (<= score max-impact-score)
)

;; Registers a new fisher with vessel and licensing information
(define-public (register-fisher (name (string-ascii 50)) 
                                (vessel (string-ascii 50)) 
                                (license (string-ascii 20)))
    (let ((registrant tx-sender))
        ;; Ensure all registration data is properly formatted
        (asserts! (is-valid-text name) ERR-INVALID-DATA)
        (asserts! (is-valid-text vessel) ERR-INVALID-DATA)
        (asserts! (is-valid-license license) ERR-INVALID-DATA)
        (asserts! (is-none (map-get? fisher-profiles { fisher-id: registrant })) ERR-FISHER-ALREADY-REGISTERED)
        
        ;; Create fisher profile with initial sustainability metrics
        (map-set fisher-profiles 
            { fisher-id: registrant }
            {
                full-name: name,
                vessel-name: vessel,
                license-number: license,
                registration-height: block-height,
                is-active: true,
                total-catch: u0,
                sustainability-score: u0,
                last-update-height: block-height
            }
        )
        (var-set fisher-count (+ (var-get fisher-count) u1))
        (ok registrant)
    )
)

;; Issues a sustainability certification to a qualifying fisher
(define-public (issue-certification (fisher principal) 
                                    (cert-category (string-ascii 30)) 
                                    (cert-score uint))
    (let ((cert-number (var-get next-cert-id))
          (issue-height block-height)
          (expiry-height (+ block-height certification-validity-days)))
        ;; Verify issuer has authority to grant certifications
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-principal fisher) ERR-INVALID-DATA)
        (asserts! (is-valid-short-text cert-category) ERR-INVALID-DATA)
        (asserts! (is-valid-score cert-score) ERR-INSUFFICIENT-SUSTAINABILITY-SCORE)
        (asserts! (is-some (map-get? fisher-profiles { fisher-id: fisher })) ERR-FISHER-NOT-FOUND)
        
        ;; Create certification record with expiration tracking
        (map-set certifications
            { cert-id: cert-number }
            {
                fisher-id: fisher,
                issued-at-height: issue-height,
                expires-at-height: expiry-height,
                cert-type: cert-category,
                score: cert-score,
                issuer: tx-sender,
                is-valid: true
            }
        )
        (var-set next-cert-id (+ cert-number u1))
        (ok cert-number)
    )
)

;; Records a fishing trip with catch details and location data
(define-public (log-fishing-trip (species (string-ascii 30))
                                 (amount uint)
                                 (lat int)
                                 (lon int)
                                 (gear (string-ascii 30)))
    (let ((log-id (var-get next-record-id))
          (profile (unwrap! (map-get? fisher-profiles { fisher-id: tx-sender }) ERR-FISHER-NOT-FOUND))
          (quota-info (map-get? species-quotas { species-name: species }))
          (gear-info (map-get? fishing-gear { gear-name: gear })))
        
        ;; Verify all trip data meets validation requirements
        (asserts! (is-valid-short-text species) ERR-INVALID-DATA)
        (asserts! (is-valid-catch amount) ERR-INVALID-CATCH-AMOUNT)
        (asserts! (is-valid-short-text gear) ERR-INVALID-DATA)
        
        ;; Confirm geographic coordinates are within valid ranges
        (asserts! (and (<= lat max-latitude) (>= lat min-latitude)) ERR-INVALID-COORDINATES)
        (asserts! (and (<= lon max-longitude) (>= lon min-longitude)) ERR-INVALID-COORDINATES)
        
        ;; Check that catch doesn't exceed species quota limits
        (match quota-info
            quota (asserts! (<= (+ (get quota-used quota) amount) (get annual-quota quota)) ERR-QUOTA-EXCEEDED)
            true
        )
        
        ;; Verify fishing equipment is approved for use
        (match gear-info
            equipment (asserts! (get is-approved equipment) ERR-EQUIPMENT-NOT-APPROVED)
            false
        )
        
        ;; Calculate trip sustainability score based on gear rating
        (let ((trip-score (match gear-info
                           equipment (get sustainability-rating equipment)
                           u50)))
            
            ;; Store fishing trip details for regulatory compliance
            (map-set activity-records
                { record-id: log-id }
                {
                    fisher-id: tx-sender,
                    timestamp-height: block-height,
                    species: species,
                    catch-amount: amount,
                    latitude: lat,
                    longitude: lon,
                    gear-type: gear,
                    sustainability-rating: trip-score
                }
            )
            
            ;; Update fisher's cumulative statistics and sustainability metrics
            (map-set fisher-profiles
                { fisher-id: tx-sender }
                (merge profile {
                    total-catch: (+ (get total-catch profile) amount),
                    sustainability-score: (/ (+ (* (get sustainability-score profile) (get total-catch profile))
                                               (* trip-score amount))
                                            (+ (get total-catch profile) amount)),
                    last-update-height: block-height
                })
            )
            
            ;; Update species quota utilization tracking
            (match quota-info
                quota (map-set species-quotas
                        { species-name: species }
                        (merge quota {
                            quota-used: (+ (get quota-used quota) amount)
                        }))
                true
            )
            
            (var-set next-record-id (+ log-id u1))
            (ok log-id)
        )
    )
)

;; Calculates reward amount for sustainable fishing practices
(define-public (calculate-reward (fisher principal))
    (let ((profile (unwrap! (map-get? fisher-profiles { fisher-id: fisher }) ERR-FISHER-NOT-FOUND))
          (score (get sustainability-score profile))
          (catch (get total-catch profile)))
        ;; Verify fisher meets minimum sustainability requirements
        (asserts! (is-valid-principal fisher) ERR-INVALID-DATA)
        (asserts! (>= score min-certification-score) ERR-INSUFFICIENT-SUSTAINABILITY-SCORE)
        
        ;; Compute reward based on catch volume and sustainability performance
        (let ((reward (* (* catch score) reward-multiplier)))
            (asserts! (> reward u0) ERR-REWARD-CALCULATION-FAILED)
            (var-set total-rewards (+ (var-get total-rewards) reward))
            (ok reward)
        )
    )
)

;; Defines catch limits and fishing seasons for a species
(define-public (set-species-quota (species (string-ascii 30))
                                  (quota uint)
                                  (season-start uint)
                                  (season-end uint)
                                  (min-size uint))
    (begin
        ;; Verify caller has regulatory authority
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-short-text species) ERR-INVALID-DATA)
        (asserts! (is-valid-quota quota) ERR-INVALID-DATA)
        (asserts! (> season-end season-start) ERR-INVALID-DATA)
        (asserts! (> min-size u0) ERR-INVALID-DATA)
        
        ;; Establish quota and seasonal regulations for species
        (map-set species-quotas
            { species-name: species }
            {
                annual-quota: quota,
                quota-used: u0,
                season-start-height: season-start,
                season-end-height: season-end,
                min-size-cm: min-size
            }
        )
        (ok true)
    )
)

;; Approves fishing equipment with sustainability ratings
(define-public (approve-gear (equipment (string-ascii 30))
                             (rating uint)
                             (impact uint))
    (begin
        ;; Verify caller has regulatory authority
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-short-text equipment) ERR-INVALID-DATA)
        (asserts! (is-valid-score rating) ERR-INVALID-DATA)
        (asserts! (is-valid-impact impact) ERR-INVALID-DATA)
        
        ;; Register gear with environmental impact assessment
        (map-set fishing-gear
            { gear-name: equipment }
            {
                sustainability-rating: rating,
                is-approved: true,
                environmental-impact: impact
            }
        )
        (ok true)
    )
)

;; Revokes a certification for compliance violations
(define-public (revoke-certification (cert-number uint))
    (let ((cert (unwrap! (map-get? certifications { cert-id: cert-number }) ERR-CERTIFICATION-NOT-FOUND)))
        ;; Verify caller has regulatory authority
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> cert-number u0) ERR-INVALID-DATA)
        
        ;; Deactivate certification while preserving audit trail
        (map-set certifications
            { cert-id: cert-number }
            (merge cert { is-valid: false })
        )
        (ok true)
    )
)

;; Checks if fisher has any valid active certifications
(define-read-only (has-valid-certification (fisher principal))
    (let ((max-id (var-get next-cert-id)))
        (or 
            (is-cert-valid fisher u1 max-id)
            (is-cert-valid fisher u2 max-id)
            (is-cert-valid fisher u3 max-id)
            (is-cert-valid fisher u4 max-id)
            (is-cert-valid fisher u5 max-id)
            (is-cert-valid fisher u6 max-id)
            (is-cert-valid fisher u7 max-id)
            (is-cert-valid fisher u8 max-id)
            (is-cert-valid fisher u9 max-id)
            (is-cert-valid fisher u10 max-id)
        )
    )
)

;; Helper function to verify specific certification validity
(define-private (is-cert-valid (fisher principal) (cert-number uint) (max-id uint))
    (if (>= cert-number max-id)
        false
        (match (map-get? certifications { cert-id: cert-number })
            cert (and (is-eq (get fisher-id cert) fisher)
                     (get is-valid cert)
                     (> (get expires-at-height cert) block-height))
            false
        )
    )
)

;; Validates a specific certification for a fisher
(define-read-only (check-certification (fisher principal) (cert-number uint))
    (match (map-get? certifications { cert-id: cert-number })
        cert (and (is-eq (get fisher-id cert) fisher)
                 (get is-valid cert)
                 (> (get expires-at-height cert) block-height))
        false
    )
)

;; Retrieves complete fisher profile information
(define-read-only (get-fisher-info (fisher principal))
    (map-get? fisher-profiles { fisher-id: fisher })
)

;; Retrieves certification details by identifier
(define-read-only (get-certification-info (cert-number uint))
    (map-get? certifications { cert-id: cert-number })
)

;; Retrieves fishing activity record by identifier
(define-read-only (get-activity-info (record-number uint))
    (map-get? activity-records { record-id: record-number })
)

;; Retrieves quota and seasonal data for a species
(define-read-only (get-quota-info (species (string-ascii 30)))
    (map-get? species-quotas { species-name: species })
)

;; Retrieves gear approval and rating information
(define-read-only (get-gear-info (equipment (string-ascii 30)))
    (map-get? fishing-gear { gear-name: equipment })
)

;; Retrieves comprehensive system-wide statistics
(define-read-only (get-system-stats)
    {
        registered-fishers: (var-get fisher-count),
        next-cert-id: (var-get next-cert-id),
        next-record-id: (var-get next-record-id),
        rewards-distributed: (var-get total-rewards),
        contract-owner: contract-owner
    }
)