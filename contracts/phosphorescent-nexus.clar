;; Phosphorescent Data Convergence Hub

;; =========================================
;; Core System Constants
;; =========================================

;; Primary administrator identity
(define-constant NEXUS-ADMINISTRATOR tx-sender)

;; System fault codes for error handling
(define-constant FAULT-DISCOVERY-METRICS-INVALID (err u304))
(define-constant FAULT-RESEARCHER-ACCESS-DENIED (err u305))
(define-constant FAULT-RECIPIENT-ADDRESS-INVALID (err u306))
(define-constant FAULT-ADMIN-PRIVILEGE-REQUIRED (err u307))
(define-constant FAULT-ARCHIVE-PERMISSION-MISSING (err u308))
(define-constant FAULT-RECORD-NOT-LOCATED (err u301))
(define-constant FAULT-DUPLICATE-RECORD-EXISTS (err u302))
(define-constant FAULT-RECORD-IDENTIFIER-CORRUPTED (err u303))

;; =========================================
;; Memory Storage Architecture
;; =========================================

;; Archive access control matrix
(define-map archive-access-matrix
  { record-identifier: uint, researcher: principal }
  { access-granted: bool }
)

;; Sequential record numbering system
(define-data-var global-record-sequence uint u0)

;; Main repository for quantum discoveries
(define-map quantum-discovery-vault
  { record-identifier: uint }
  {
    discovery-name: (string-ascii 64),
    researcher-principal: principal,
    significance-rating: uint,
    timestamp-block: uint,
    research-summary: (string-ascii 128),
    classification-tags: (list 10 (string-ascii 32))
  }
)

;; =========================================
;; Internal Validation Mechanisms
;; =========================================

;; Determines if record exists in vault
(define-private (record-exists-in-vault? (record-identifier uint))
  (is-some (map-get? quantum-discovery-vault { record-identifier: record-identifier }))
)

;; Validates researcher ownership of discovery
(define-private (validate-researcher-ownership? (record-identifier uint) (researcher-principal principal))
  (match (map-get? quantum-discovery-vault { record-identifier: record-identifier })
    discovery-data (is-eq (get researcher-principal discovery-data) researcher-principal)
    false
  )
)

;; Content length boundary verification
(define-private (check-content-boundaries (content-data (string-ascii 64)) (minimum-chars uint) (maximum-chars uint))
  (and 
    (>= (len content-data) minimum-chars)
    (<= (len content-data) maximum-chars)
  )
)

;; Advances sequence counter and returns previous value
(define-private (advance-sequence-counter)
  (let ((current-sequence (var-get global-record-sequence)))
    (var-set global-record-sequence (+ current-sequence u1))
    (ok current-sequence)
  )
)

;; Extracts significance rating from discovery record
(define-private (extract-significance-rating (record-identifier uint))
  (default-to u0 
    (get significance-rating 
      (map-get? quantum-discovery-vault { record-identifier: record-identifier })
    )
  )
)

;; Validates individual classification tag format
(define-private (verify-classification-tag? (tag-content (string-ascii 32)))
  (and 
    (> (len tag-content) u0)
    (< (len tag-content) u33)
  )
)

;; Validates entire classification tag collection
(define-private (verify-classification-collection? (tag-collection (list 10 (string-ascii 32))))
  (and
    (> (len tag-collection) u0)
    (<= (len tag-collection) u10)
    (is-eq (len (filter verify-classification-tag? tag-collection)) (len tag-collection))
  )
)

;; =========================================
;; Primary Repository Operations
;; =========================================

;; Records new quantum discovery in the nexus
(define-public (register-quantum-discovery (discovery-name (string-ascii 64)) (significance-rating uint) (research-summary (string-ascii 128)) (classification-tags (list 10 (string-ascii 32))))
  (let
    (
      (new-record-id (+ (var-get global-record-sequence) u1))
    )
    ;; Input parameter validation sequence
    (asserts! (and (> (len discovery-name) u0) (< (len discovery-name) u65)) FAULT-RECORD-IDENTIFIER-CORRUPTED)
    (asserts! (and (> significance-rating u0) (< significance-rating u1000000000)) FAULT-DISCOVERY-METRICS-INVALID)
    (asserts! (and (> (len research-summary) u0) (< (len research-summary) u129)) FAULT-RECORD-IDENTIFIER-CORRUPTED)
    (asserts! (verify-classification-collection? classification-tags) FAULT-RECORD-IDENTIFIER-CORRUPTED)

    ;; Store discovery data in quantum vault
    (map-insert quantum-discovery-vault
      { record-identifier: new-record-id }
      {
        discovery-name: discovery-name,
        researcher-principal: tx-sender,
        significance-rating: significance-rating,
        timestamp-block: block-height,
        research-summary: research-summary,
        classification-tags: classification-tags
      }
    )

    ;; Establish archive access privileges for researcher
    (map-insert archive-access-matrix
      { record-identifier: new-record-id, researcher: tx-sender }
      { access-granted: true }
    )

    ;; Update global sequence tracker
    (var-set global-record-sequence new-record-id)
    (ok new-record-id)
  )
)

;; Retrieves research summary from discovery record
(define-public (retrieve-research-summary (record-identifier uint))
  (let
    (
      (discovery-data (unwrap! (map-get? quantum-discovery-vault { record-identifier: record-identifier }) FAULT-RECORD-NOT-LOCATED))
    )
    (ok (get research-summary discovery-data))
  )
)

;; Validates researcher access permissions for specific record
(define-public (validate-researcher-access (record-identifier uint) (researcher principal))
  (let
    (
      (access-data (map-get? archive-access-matrix { record-identifier: record-identifier, researcher: researcher }))
    )
    (ok (is-some access-data))
  )
)

;; Calculates total classification tags for discovery
(define-public (calculate-tag-count (record-identifier uint))
  (let
    (
      (discovery-data (unwrap! (map-get? quantum-discovery-vault { record-identifier: record-identifier }) FAULT-RECORD-NOT-LOCATED))
    )
    (ok (len (get classification-tags discovery-data)))
  )
)

;; Validates discovery name format specifications
(define-public (validate-name-format (discovery-name (string-ascii 64)))
  (ok (and (> (len discovery-name) u0) (<= (len discovery-name) u64)))
)

;; Reassigns discovery ownership to different researcher
(define-public (reassign-discovery-ownership (record-identifier uint) (target-researcher principal))
  (let
    (
      (discovery-data (unwrap! (map-get? quantum-discovery-vault { record-identifier: record-identifier }) FAULT-RECORD-NOT-LOCATED))
    )
    (asserts! (record-exists-in-vault? record-identifier) FAULT-RECORD-NOT-LOCATED)
    (asserts! (is-eq (get researcher-principal discovery-data) tx-sender) FAULT-RESEARCHER-ACCESS-DENIED)

    ;; Update ownership information
    (map-set quantum-discovery-vault
      { record-identifier: record-identifier }
      (merge discovery-data { researcher-principal: target-researcher })
    )
    (ok true)
  )
)

;; Modifies existing discovery record with updated information
(define-public (modify-discovery-metadata (record-identifier uint) (updated-name (string-ascii 64)) (updated-rating uint) (updated-summary (string-ascii 128)) (updated-tags (list 10 (string-ascii 32))))
  (let
    (
      (discovery-data (unwrap! (map-get? quantum-discovery-vault { record-identifier: record-identifier }) FAULT-RECORD-NOT-LOCATED))
    )
    ;; Authorization and input validation
    (asserts! (record-exists-in-vault? record-identifier) FAULT-RECORD-NOT-LOCATED)
    (asserts! (is-eq (get researcher-principal discovery-data) tx-sender) FAULT-RESEARCHER-ACCESS-DENIED)
    (asserts! (and (> (len updated-name) u0) (< (len updated-name) u65)) FAULT-RECORD-IDENTIFIER-CORRUPTED)
    (asserts! (and (> updated-rating u0) (< updated-rating u1000000000)) FAULT-DISCOVERY-METRICS-INVALID)
    (asserts! (and (> (len updated-summary) u0) (< (len updated-summary) u129)) FAULT-RECORD-IDENTIFIER-CORRUPTED)
    (asserts! (verify-classification-collection? updated-tags) FAULT-RECORD-IDENTIFIER-CORRUPTED)

    ;; Execute comprehensive metadata update
    (map-set quantum-discovery-vault
      { record-identifier: record-identifier }
      (merge discovery-data { 
        discovery-name: updated-name, 
        significance-rating: updated-rating, 
        research-summary: updated-summary, 
        classification-tags: updated-tags 
      })
    )
    (ok true)
  )
)

;; Permanently removes discovery record from quantum vault
(define-public (purge-discovery-record (record-identifier uint))
  (let
    (
      (discovery-data (unwrap! (map-get? quantum-discovery-vault { record-identifier: record-identifier }) FAULT-RECORD-NOT-LOCATED))
    )
    (asserts! (record-exists-in-vault? record-identifier) FAULT-RECORD-NOT-LOCATED)
    (asserts! (is-eq (get researcher-principal discovery-data) tx-sender) FAULT-RESEARCHER-ACCESS-DENIED)

    ;; Execute permanent record deletion
    (map-delete quantum-discovery-vault { record-identifier: record-identifier })
    (ok true)
  )
)

