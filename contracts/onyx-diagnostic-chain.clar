;; onyx-diagnostic-chain
;; Distributed clinical record preservation infrastructure

;; Core system administrator designation
(define-constant quantum-registry-admin tx-sender)

;; Comprehensive error response mappings for system operations
(define-constant ERR_RECORD_NOT_FOUND (err u801))
(define-constant ERR_DUPLICATE_ENTRY (err u802)) 
(define-constant ERR_SIZE_LIMIT_EXCEEDED (err u803))
(define-constant ERR_UNAUTHORIZED_ACCESS (err u804))
(define-constant ERR_UNKNOWN_PROVIDER (err u805))
(define-constant ERR_ADMIN_ONLY (err u806))
(define-constant ERR_INVALID_FORMAT (err u807))
(define-constant ERR_CLASSIFICATION_ERROR (err u808))
(define-constant ERR_PERMISSION_DENIED (err u809))

;; Global registry tracking mechanism
(define-data-var global-record-sequence uint u0)

;; Primary clinical record storage architecture
(define-map clinical-data-vault
  { record-sequence-id: uint }
  {
    patient-reference-code: (string-ascii 64),
    healthcare-authority: principal,
    data-payload-size: uint,
    creation-block: uint,
    medical-annotation: (string-ascii 128),
    taxonomy-labels: (list 10 (string-ascii 32))
  }
)

;; Access control management system
(define-map access-permission-matrix
  { record-sequence-id: uint, requesting-entity: principal }
  { granted-access: bool }
)

;; Internal taxonomy validation processor
(define-private (taxonomy-label-validator (single-label (string-ascii 32)))
  (and
    (> (len single-label) u0)
    (< (len single-label) u33)
  )
)

;; Comprehensive taxonomy collection verification
(define-private (taxonomy-collection-validator (label-collection (list 10 (string-ascii 32))))
  (and
    (> (len label-collection) u0)
    (<= (len label-collection) u10)
    (is-eq (len (filter taxonomy-label-validator label-collection)) (len label-collection))
  )
)

;; Record existence verification utility
(define-private (verify-record-existence (sequence-id uint))
  (is-some (map-get? clinical-data-vault { record-sequence-id: sequence-id }))
)

;; Provider ownership authentication checker
(define-private (authenticate-provider-ownership (sequence-id uint) (provider-principal principal))
  (match (map-get? clinical-data-vault { record-sequence-id: sequence-id })
    record-data (is-eq (get healthcare-authority record-data) provider-principal)
    false
  )
)

;; Data payload size extraction function
(define-private (extract-payload-size (sequence-id uint))
  (default-to u0
    (get data-payload-size
      (map-get? clinical-data-vault { record-sequence-id: sequence-id })
    )
  )
)

;; Primary clinical record registration endpoint
(define-public (establish-clinical-record
  (patient-reference-code (string-ascii 64))
  (data-payload-size uint)
  (medical-annotation (string-ascii 128))
  (taxonomy-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (new-sequence-id (+ (var-get global-record-sequence) u1))
    )
    (asserts! (> (len patient-reference-code) u0) ERR_INVALID_FORMAT)
    (asserts! (< (len patient-reference-code) u65) ERR_INVALID_FORMAT)
    (asserts! (> data-payload-size u0) ERR_SIZE_LIMIT_EXCEEDED)
    (asserts! (< data-payload-size u1000000000) ERR_SIZE_LIMIT_EXCEEDED)
    (asserts! (> (len medical-annotation) u0) ERR_INVALID_FORMAT)
    (asserts! (< (len medical-annotation) u129) ERR_INVALID_FORMAT)
    (asserts! (taxonomy-collection-validator taxonomy-labels) ERR_CLASSIFICATION_ERROR)

    (map-insert clinical-data-vault
      { record-sequence-id: new-sequence-id }
      {
        patient-reference-code: patient-reference-code,
        healthcare-authority: tx-sender,
        data-payload-size: data-payload-size,
        creation-block: block-height,
        medical-annotation: medical-annotation,
        taxonomy-labels: taxonomy-labels
      }
    )

    (map-insert access-permission-matrix
      { record-sequence-id: new-sequence-id, requesting-entity: tx-sender }
      { granted-access: true }
    )

    (var-set global-record-sequence new-sequence-id)
    (ok new-sequence-id)
  )
)

;; Healthcare authority transfer mechanism
(define-public (transfer-healthcare-authority (sequence-id uint) (target-authority principal))
  (let
    (
      (current-record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (verify-record-existence sequence-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get healthcare-authority current-record-data) tx-sender) ERR_UNAUTHORIZED_ACCESS)

    (map-set clinical-data-vault
      { record-sequence-id: sequence-id }
      (merge current-record-data { healthcare-authority: target-authority })
    )
    (ok true)
  )
)

;; Taxonomy classification retrieval service
(define-public (fetch-taxonomy-classifications (sequence-id uint))
  (let
    (
      (record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get taxonomy-labels record-data))
  )
)

;; Healthcare authority inquiry endpoint
(define-public (inquire-healthcare-authority (sequence-id uint))
  (let
    (
      (record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get healthcare-authority record-data))
  )
)

;; Creation timestamp lookup service
(define-public (lookup-creation-timestamp (sequence-id uint))
  (let
    (
      (record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get creation-block record-data))
  )
)

;; Global sequence counter reporting
(define-public (report-global-sequence-count)
  (ok (var-get global-record-sequence))
)

;; Data payload size inquiry function
(define-public (inquire-payload-dimensions (sequence-id uint))
  (let
    (
      (record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get data-payload-size record-data))
  )
)

;; Medical annotation extraction service
(define-public (extract-medical-annotation (sequence-id uint))
  (let
    (
      (record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get medical-annotation record-data))
  )
)

;; Access permission verification endpoint
(define-public (validate-access-permission (sequence-id uint) (requesting-entity principal))
  (let
    (
      (permission-data (unwrap! (map-get? access-permission-matrix { record-sequence-id: sequence-id, requesting-entity: requesting-entity }) ERR_PERMISSION_DENIED))
    )
    (ok (get granted-access permission-data))
  )
)

;; Comprehensive record metadata update facility
(define-public (modify-record-metadata
  (sequence-id uint)
  (updated-patient-reference (string-ascii 64))
  (updated-payload-size uint)
  (updated-medical-annotation (string-ascii 128))
  (updated-taxonomy-labels (list 10 (string-ascii 32)))
)
  (let
    (
      (existing-record-data (unwrap! (map-get? clinical-data-vault { record-sequence-id: sequence-id }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (verify-record-existence sequence-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get healthcare-authority existing-record-data) tx-sender) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (> (len updated-patient-reference) u0) ERR_INVALID_FORMAT)
    (asserts! (< (len updated-patient-reference) u65) ERR_INVALID_FORMAT)
    (asserts! (> updated-payload-size u0) ERR_SIZE_LIMIT_EXCEEDED)
    (asserts! (< updated-payload-size u1000000000) ERR_SIZE_LIMIT_EXCEEDED)
    (asserts! (> (len updated-medical-annotation) u0) ERR_INVALID_FORMAT)
    (asserts! (< (len updated-medical-annotation) u129) ERR_INVALID_FORMAT)
    (asserts! (taxonomy-collection-validator updated-taxonomy-labels) ERR_CLASSIFICATION_ERROR)

    (map-set clinical-data-vault
      { record-sequence-id: sequence-id }
      (merge existing-record-data {
        patient-reference-code: updated-patient-reference,
        data-payload-size: updated-payload-size,
        medical-annotation: updated-medical-annotation,
        taxonomy-labels: updated-taxonomy-labels
      })
    )
    (ok true)
  )
)

