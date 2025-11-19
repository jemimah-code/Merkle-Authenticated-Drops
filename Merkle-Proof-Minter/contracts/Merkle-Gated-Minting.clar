;; NFT Drop Platform with Merkle-Tree Authentication
;; A comprehensive smart contract for managing limited-edition digital collectible drops with whitelist management,
;; merkle proof verification, revenue distribution, and authenticity tracking for each minted item

(define-constant contract-owner tx-sender)
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-DROP-NOT-FOUND (err u101))
(define-constant ERR-DROP-NOT-ACTIVE (err u102))
(define-constant ERR-DROP-TIME-ENDED (err u103))
(define-constant ERR-INSUFFICIENT-REMAINING-SUPPLY (err u104))
(define-constant ERR-ALREADY-MINTED-MAX (err u105))
(define-constant ERR-INVALID-MERKLE-PROOF (err u106))
(define-constant ERR-INVALID-MERKLE-ROOT-VALUE (err u107))
(define-constant ERR-INVALID-DROP-IDENTIFIER (err u108))
(define-constant ERR-INVALID-PRICE-VALUE (err u109))
(define-constant ERR-PAYMENT-TRANSFER-FAILED (err u110))
(define-constant ERR-INVALID-TIME-RANGE (err u111))
(define-constant ERR-INVALID-SUPPLY-AMOUNT (err u112))
(define-constant ERR-INVALID-METADATA-URI (err u113))
(define-constant ERR-WHITELIST-CAPACITY-EXCEEDED (err u114))
(define-constant ERR-USER-NOT-WHITELISTED (err u115))
(define-constant ERR-INVALID-DESCRIPTION-FORMAT (err u116))
(define-constant ERR-INVALID-TREASURY-ADDRESS (err u117))

(define-map collection-drops
  { drop-identifier: uint }
  {
    drop-creator: principal,
    collection-name: (string-ascii 50),
    collection-description: (string-ascii 500),
    collection-image-uri: (string-ascii 200),
    maximum-supply: uint,
    current-minted-count: uint,
    item-price: uint,
    drop-start-time: uint,
    drop-end-time: uint,
    merkle-tree-root: (buff 32),
    active-status: bool,
    whitelist-required: bool,
    metadata-base-uri: (string-ascii 200)
  }
)

(define-map participant-mint-records
  { drop-identifier: uint, participant-address: principal }
  { 
    total-minted-by-user: uint,
    last-mint-timestamp: uint
  }
)

(define-map drop-whitelist-registry
  { drop-identifier: uint, participant-address: principal }
  { 
    whitelist-approved: bool,
    maximum-allowed-mints: uint
  }
)

(define-map drop-revenue-statistics
  { drop-identifier: uint }
  {
    total-unique-participants: uint,
    cumulative-revenue: uint,
    most-recent-mint-time: uint
  }
)

(define-map verified-collectible-items
  { drop-identifier: uint, collectible-item-id: uint }
  {
    current-owner: principal,
    original-mint-timestamp: uint,
    item-metadata-hash: (buff 32),
    authenticity-rating: uint
  }
)

(define-data-var drop-id-counter uint u1)
(define-data-var platform-fee-basis-points uint u250)
(define-data-var platform-treasury-address principal contract-owner)

(define-read-only (fetch-drop-details (drop-identifier uint))
  (map-get? collection-drops { drop-identifier: drop-identifier })
)

(define-read-only (fetch-participant-mint-history (drop-identifier uint) (participant-address principal))
  (default-to 
    { total-minted-by-user: u0, last-mint-timestamp: u0 }
    (map-get? participant-mint-records { drop-identifier: drop-identifier, participant-address: participant-address })
  )
)

(define-read-only (fetch-whitelist-eligibility (drop-identifier uint) (participant-address principal))
  (map-get? drop-whitelist-registry { drop-identifier: drop-identifier, participant-address: participant-address })
)

(define-read-only (fetch-drop-revenue-statistics (drop-identifier uint))
  (map-get? drop-revenue-statistics { drop-identifier: drop-identifier })
)

(define-read-only (fetch-verified-collectible (drop-identifier uint) (collectible-item-id uint))
  (map-get? verified-collectible-items { drop-identifier: drop-identifier, collectible-item-id: collectible-item-id })
)

(define-read-only (fetch-platform-fee-rate)
  (var-get platform-fee-basis-points)
)

(define-read-only (fetch-treasury-address)
  (var-get platform-treasury-address)
)

(define-read-only (fetch-next-drop-identifier)
  (var-get drop-id-counter)
)

(define-read-only (check-drop-currently-active (drop-identifier uint))
  (match (fetch-drop-details drop-identifier)
    drop-information
    (let
      (
        (blockchain-current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
        (configured-start-time (get drop-start-time drop-information))
        (configured-end-time (get drop-end-time drop-information))
        (drop-is-active (get active-status drop-information))
      )
      (and 
        drop-is-active
        (>= blockchain-current-time configured-start-time)
        (<= blockchain-current-time configured-end-time)
      )
    )
    false
  )
)

(define-read-only (compute-item-authenticity-score (drop-identifier uint) (participant-address principal))
  (let
    (
      (participant-mint-history (fetch-participant-mint-history drop-identifier participant-address))
      (user-total-mints (get total-minted-by-user participant-mint-history))
      (user-mint-timestamp (get last-mint-timestamp participant-mint-history))
      (blockchain-current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (ownership-duration (if (> blockchain-current-time user-mint-timestamp) (- blockchain-current-time user-mint-timestamp) u0))
    )
    (+ 
      (* user-total-mints u10)
      (/ ownership-duration u86400)
      u100
    )
  )
)

(define-read-only (validate-merkle-tree-proof (leaf-hash (buff 32)) (proof-nodes (list 10 (buff 32))) (expected-root (buff 32)))
  (is-eq (fold process-merkle-proof-node proof-nodes leaf-hash) expected-root)
)

(define-read-only (process-merkle-proof-node (sibling-node (buff 32)) (accumulated-hash (buff 32)))
  (keccak256 (concat accumulated-hash sibling-node))
)

(define-private (verify-description-validity (collection-description (string-ascii 500)))
  (let
    (
      (description-character-length (len collection-description))
    )
    (and 
      (> description-character-length u0)
      (<= description-character-length u500)
      (not (is-eq collection-description ""))
    )
  )
)

(define-private (verify-price-validity (item-price uint))
  (and 
    (>= item-price u0)
    (<= item-price u1000000000000)
  )
)

(define-private (verify-merkle-root-validity (merkle-tree-root (buff 32)))
  (not (is-eq merkle-tree-root 0x0000000000000000000000000000000000000000000000000000000000000000))
)

(define-private (verify-metadata-uri-format (metadata-base-uri (string-ascii 200)))
  (let
    (
      (uri-character-length (len metadata-base-uri))
    )
    (and 
      (> uri-character-length u0)
      (<= uri-character-length u200)
      (or 
        (is-eq (unwrap-panic (slice? metadata-base-uri u0 u4)) "http")
        (is-eq (unwrap-panic (slice? metadata-base-uri u0 u4)) "ipfs")
      )
    )
  )
)

(define-private (verify-treasury-address-validity (treasury-address principal))
  (not (is-eq treasury-address (as-contract tx-sender)))
)

(define-private (record-drop-revenue-statistics (drop-identifier uint) (transaction-revenue uint))
  (let
    (
      (existing-statistics (default-to 
        { total-unique-participants: u0, cumulative-revenue: u0, most-recent-mint-time: u0 }
        (fetch-drop-revenue-statistics drop-identifier)
      ))
      (blockchain-current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (map-set drop-revenue-statistics
      { drop-identifier: drop-identifier }
      {
        total-unique-participants: (+ (get total-unique-participants existing-statistics) u1),
        cumulative-revenue: (+ (get cumulative-revenue existing-statistics) transaction-revenue),
        most-recent-mint-time: blockchain-current-time
      }
    )
  )
)

(define-private (execute-payment-distribution (total-payment-amount uint) (drop-creator principal))
  (let
    (
      (platform-fee-amount (/ (* total-payment-amount (var-get platform-fee-basis-points)) u10000))
      (creator-payment-amount (- total-payment-amount platform-fee-amount))
    )
    (begin
      (try! (stx-transfer? platform-fee-amount tx-sender (var-get platform-treasury-address)))
      (try! (stx-transfer? creator-payment-amount tx-sender drop-creator))
      (ok true)
    )
  )
)

(define-public (initialize-new-drop 
  (collection-name (string-ascii 50))
  (collection-description (string-ascii 500))
  (collection-image-uri (string-ascii 200))
  (metadata-base-uri (string-ascii 200))
  (maximum-supply uint)
  (item-price uint)
  (drop-start-time uint)
  (drop-end-time uint)
  (merkle-tree-root (buff 32))
  (whitelist-required bool)
)
  (let
    (
      (new-drop-identifier (var-get drop-id-counter))
      (blockchain-current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (asserts! (> maximum-supply u0) ERR-INVALID-SUPPLY-AMOUNT)
    (asserts! (>= drop-start-time blockchain-current-time) ERR-INVALID-TIME-RANGE)
    (asserts! (> drop-end-time drop-start-time) ERR-INVALID-TIME-RANGE)
    (asserts! (> (len collection-name) u0) ERR-INVALID-METADATA-URI)
    (asserts! (> (len collection-image-uri) u0) ERR-INVALID-METADATA-URI)
    (asserts! (verify-description-validity collection-description) ERR-INVALID-DESCRIPTION-FORMAT)
    (asserts! (verify-price-validity item-price) ERR-INVALID-PRICE-VALUE)
    (asserts! (verify-merkle-root-validity merkle-tree-root) ERR-INVALID-MERKLE-ROOT-VALUE)
    (asserts! (verify-metadata-uri-format metadata-base-uri) ERR-INVALID-METADATA-URI)
    
    (map-set collection-drops
      { drop-identifier: new-drop-identifier }
      {
        drop-creator: tx-sender,
        collection-name: collection-name,
        collection-description: collection-description,
        collection-image-uri: collection-image-uri,
        maximum-supply: maximum-supply,
        current-minted-count: u0,
        item-price: item-price,
        drop-start-time: drop-start-time,
        drop-end-time: drop-end-time,
        merkle-tree-root: merkle-tree-root,
        active-status: true,
        whitelist-required: whitelist-required,
        metadata-base-uri: metadata-base-uri
      }
    )
    
    (map-set drop-revenue-statistics
      { drop-identifier: new-drop-identifier }
      {
        total-unique-participants: u0,
        cumulative-revenue: u0,
        most-recent-mint-time: u0
      }
    )
    
    (var-set drop-id-counter (+ new-drop-identifier u1))
    (ok new-drop-identifier)
  )
)

(define-public (register-whitelist-participants (drop-identifier uint) (participant-list (list 100 { participant-address: principal, maximum-allowed-mints: uint })))
  (let
    (
      (drop-information (unwrap! (fetch-drop-details drop-identifier) ERR-DROP-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get drop-creator drop-information)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get whitelist-required drop-information) ERR-INVALID-DROP-IDENTIFIER)
    
    (ok (map process-whitelist-registration participant-list))
  )
)

(define-private (process-whitelist-registration (participant-info { participant-address: principal, maximum-allowed-mints: uint }))
  (let
    (
      (current-drop-identifier (var-get drop-id-counter))
      (participant-principal (get participant-address participant-info))
      (max-mint-allocation (get maximum-allowed-mints participant-info))
    )
    (map-set drop-whitelist-registry
      { drop-identifier: (- current-drop-identifier u1), participant-address: participant-principal }
      { whitelist-approved: true, maximum-allowed-mints: max-mint-allocation }
    )
  )
)

(define-public (execute-mint-with-merkle-proof 
  (drop-identifier uint) 
  (mint-quantity uint)
  (merkle-proof-path (list 10 (buff 32)))
)
  (let
    (
      (drop-information (unwrap! (fetch-drop-details drop-identifier) ERR-DROP-NOT-FOUND))
      (participant-mint-history (fetch-participant-mint-history drop-identifier tx-sender))
      (previously-minted-count (get total-minted-by-user participant-mint-history))
      (merkle-leaf-hash (keccak256 (concat (unwrap-panic (to-consensus-buff? tx-sender)) (unwrap-panic (to-consensus-buff? mint-quantity)))))
      (complete-transaction-cost (* mint-quantity (get item-price drop-information)))
      (blockchain-current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    
    (asserts! (check-drop-currently-active drop-identifier) ERR-DROP-NOT-ACTIVE)
    (asserts! (>= (get maximum-supply drop-information) (+ (get current-minted-count drop-information) mint-quantity)) ERR-INSUFFICIENT-REMAINING-SUPPLY)
    (asserts! (> mint-quantity u0) ERR-INVALID-DROP-IDENTIFIER)
    
    (if (get whitelist-required drop-information)
      (let
        (
          (participant-whitelist-data (unwrap! (fetch-whitelist-eligibility drop-identifier tx-sender) ERR-USER-NOT-WHITELISTED))
        )
        (asserts! (get whitelist-approved participant-whitelist-data) ERR-USER-NOT-WHITELISTED)
        (asserts! (>= (get maximum-allowed-mints participant-whitelist-data) (+ previously-minted-count mint-quantity)) ERR-ALREADY-MINTED-MAX)
      )
      true
    )
    
    (asserts! (validate-merkle-tree-proof merkle-leaf-hash merkle-proof-path (get merkle-tree-root drop-information)) ERR-INVALID-MERKLE-PROOF)
    
    (try! (execute-payment-distribution complete-transaction-cost (get drop-creator drop-information)))
    
    (map-set collection-drops
      { drop-identifier: drop-identifier }
      (merge drop-information { current-minted-count: (+ (get current-minted-count drop-information) mint-quantity) })
    )
    
    (map-set participant-mint-records
      { drop-identifier: drop-identifier, participant-address: tx-sender }
      { 
        total-minted-by-user: (+ previously-minted-count mint-quantity),
        last-mint-timestamp: blockchain-current-time
      }
    )
    
    (create-verified-collectibles drop-identifier (get current-minted-count drop-information) mint-quantity)
    
    (record-drop-revenue-statistics drop-identifier complete-transaction-cost)
    
    (ok { 
      drop-identifier: drop-identifier, 
      minted-quantity: mint-quantity, 
      total-payment: complete-transaction-cost,
      first-item-identifier: (+ (get current-minted-count drop-information) u1)
    })
  )
)

(define-private (create-verified-collectibles (drop-identifier uint) (initial-item-id uint) (mint-quantity uint))
  (let
    (
      (blockchain-current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (computed-authenticity-score (compute-item-authenticity-score drop-identifier tx-sender))
      (item-metadata-hash (keccak256 (concat 
        (concat
          (unwrap-panic (to-consensus-buff? drop-identifier))
          (unwrap-panic (to-consensus-buff? tx-sender))
        )
        (unwrap-panic (to-consensus-buff? blockchain-current-time))
      )))
    )
    (fold create-single-verified-item (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) 
      { drop-identifier: drop-identifier, initial-item-id: initial-item-id, items-created: u0, target-quantity: mint-quantity, 
        item-metadata-hash: item-metadata-hash, computed-authenticity-score: computed-authenticity-score, creation-timestamp: blockchain-current-time })
  )
)

(define-private (create-single-verified-item 
  (iteration-index uint) 
  (creation-context { drop-identifier: uint, initial-item-id: uint, items-created: uint, target-quantity: uint, 
          item-metadata-hash: (buff 32), computed-authenticity-score: uint, creation-timestamp: uint })
)
  (if (< (get items-created creation-context) (get target-quantity creation-context))
    (begin
      (map-set verified-collectible-items
        { drop-identifier: (get drop-identifier creation-context), collectible-item-id: (+ (get initial-item-id creation-context) (get items-created creation-context)) }
        {
          current-owner: tx-sender,
          original-mint-timestamp: (get creation-timestamp creation-context),
          item-metadata-hash: (get item-metadata-hash creation-context),
          authenticity-rating: (get computed-authenticity-score creation-context)
        }
      )
      (merge creation-context { items-created: (+ (get items-created creation-context) u1) })
    )
    creation-context
  )
)

(define-public (toggle-drop-active-status (drop-identifier uint))
  (let
    (
      (drop-information (unwrap! (fetch-drop-details drop-identifier) ERR-DROP-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get drop-creator drop-information)) ERR-UNAUTHORIZED-ACCESS)
    
    (map-set collection-drops
      { drop-identifier: drop-identifier }
      (merge drop-information { active-status: (not (get active-status drop-information)) })
    )
    (ok (not (get active-status drop-information)))
  )
)

(define-public (modify-platform-fee-rate (updated-fee-basis-points uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= updated-fee-basis-points u1000) ERR-INVALID-PRICE-VALUE)
    (var-set platform-fee-basis-points updated-fee-basis-points)
    (ok updated-fee-basis-points)
  )
)

(define-public (modify-treasury-address (updated-treasury-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-treasury-address-validity updated-treasury-address) ERR-INVALID-TREASURY-ADDRESS)
    (var-set platform-treasury-address updated-treasury-address)
    (ok updated-treasury-address)
  )
)

(define-public (emergency-deactivate-drop (drop-identifier uint))
  (let
    (
      (drop-information (unwrap! (fetch-drop-details drop-identifier) ERR-DROP-NOT-FOUND))
    )
    (asserts! (or 
      (is-eq tx-sender contract-owner) 
      (is-eq tx-sender (get drop-creator drop-information))
    ) ERR-UNAUTHORIZED-ACCESS)
    
    (map-set collection-drops
      { drop-identifier: drop-identifier }
      (merge drop-information { active-status: false })
    )
    (ok true)
  )
)

(define-public (transfer-verified-collectible-ownership (drop-identifier uint) (collectible-item-id uint) (new-owner-address principal))
  (let
    (
      (collectible-data (unwrap! (fetch-verified-collectible drop-identifier collectible-item-id) ERR-DROP-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get current-owner collectible-data)) ERR-UNAUTHORIZED-ACCESS)
    
    (map-set verified-collectible-items
      { drop-identifier: drop-identifier, collectible-item-id: collectible-item-id }
      (merge collectible-data { current-owner: new-owner-address })
    )
    (ok true)
  )
)

(begin
  (var-set drop-id-counter u1)
  (var-set platform-fee-basis-points u250)
  (var-set platform-treasury-address contract-owner)
)