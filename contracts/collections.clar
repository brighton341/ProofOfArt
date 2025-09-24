;; Digital Art Gallery Contract
;; This contract manages art collections and viewing permissions for digital galleries on Stacks

;; Constants
(define-constant ERR-NOT-CURATOR (err u100))
(define-constant ERR-ARTWORK-NOT-FOUND (err u101))
(define-constant ERR-INVALID-ACCESS-LEVEL (err u102))
(define-constant ERR-PIECE-EXISTS (err u103))
(define-constant ERR-EXHIBITION-EXPIRED (err u104))
(define-constant ERR-INVALID-EXHIBITION-TIME (err u105))
(define-constant ERR-INVALID-INPUT (err u106))
(define-constant ERR-INVALID-ARTWORK-ID (err u107))
(define-constant ERR-INVALID-ARTWORK (err u108))
(define-constant ERR-INVALID-MEDIUM (err u109))

;; Access level constants
(define-constant ACCESS-VISITOR "visitor")
(define-constant ACCESS-COLLECTOR "collector")
(define-constant ACCESS-CURATOR "curator")
(define-constant ACCESS-NONE "none")

;; Gallery action constants
(define-constant ACTION-VIEW "view")
(define-constant ACTION-DISPLAY "display")
(define-constant ACTION-MODIFY "modify")
(define-constant ACTION-REMOVE "remove")
(define-constant ACTION-INVITE "invite")
(define-constant ACTION-RESTRICT "restrict")
(define-constant ACTION-ARCHIVE-REQ "archive-req")

;; Data structures

;; Artwork collection structure
(define-map artwork-collection
  { gallery-owner: principal, artwork-id: (string-ascii 36) }
  { 
    artwork-data: (string-ascii 1024),
    medium-type: (string-ascii 64),
    is-private: bool,
    created-at: uint,
    last-modified: uint
  }
)

;; Gallery access permissions
(define-map gallery-access
  { gallery-owner: principal, artwork-id: (string-ascii 36), visitor: principal }
  {
    access-level: (string-ascii 10),
    exhibition-end: uint,
    can-revoke: bool
  }
)

;; Gallery visit logs
(define-map visit-logs
  { gallery-owner: principal, artwork-id: (string-ascii 36), visited-at: uint }
  {
    visitor: principal,
    activity: (string-ascii 10)
  }
)

;; Gallery owner preferences
(define-map gallery-preferences
  { owner: principal }
  {
    default-access: (string-ascii 10),
    track-visits: bool,
    private-by-default: bool
  }
)

;; Private functions

;; Validate access level
(define-private (is-valid-access-level (access-level (string-ascii 10)))
  (or 
    (is-eq access-level ACCESS-VISITOR)
    (is-eq access-level ACCESS-COLLECTOR)
    (is-eq access-level ACCESS-CURATOR)
    (is-eq access-level ACCESS-NONE)
  )
)

;; Validate artwork ID
(define-private (is-valid-artwork-id (artwork-id (string-ascii 36)))
  (> (len artwork-id) u0)
)

;; Check gallery access permissions
(define-private (has-gallery-access (owner principal) (artwork-id (string-ascii 36)) (visitor principal) (required-access (string-ascii 10)))
  (let (
    (access-data (map-get? gallery-access { gallery-owner: owner, artwork-id: artwork-id, visitor: visitor }))
    (is-owner (is-eq owner visitor))
  )
    (if is-owner
      true
      (if (is-none access-data)
        false
        (let (
          (access (get access-level (unwrap-panic access-data)))
          (exhibition-end (get exhibition-end (unwrap-panic access-data)))
          (current-height block-height)
        )
          (and
            (or (is-eq access ACCESS-CURATOR) (is-eq access required-access))
            (or (is-eq exhibition-end u0) (> exhibition-end current-height))
          )
        )
      )
    )
  )
)

;; Record gallery visit
(define-private (record-visit (owner principal) (artwork-id (string-ascii 36)) (visitor principal) (activity (string-ascii 10)))
  (let (
    (preferences (default-to 
                    { default-access: ACCESS-NONE, track-visits: true, private-by-default: false } 
                    (map-get? gallery-preferences { owner: owner })))
    (should-track (get track-visits preferences))
  )
    (if should-track
      (map-set visit-logs 
        { gallery-owner: owner, artwork-id: artwork-id, visited-at: block-height }
        { visitor: visitor, activity: activity }
      )
      true
    )
  )
)

;; Public functions

;; Setup gallery preferences
(define-public (setup-gallery-preferences (default-access (string-ascii 10)) (track-visits bool) (private-by-default bool))
  (let (
    (curator tx-sender)
    (existing-prefs (map-get? gallery-preferences { owner: curator }))
  )
    (asserts! (is-valid-access-level default-access) ERR-INVALID-ACCESS-LEVEL)
    
    (map-set gallery-preferences
      { owner: curator }
      { 
        default-access: default-access,
        track-visits: track-visits,
        private-by-default: private-by-default
      }
    )
    (ok true)
  )
)

;; Display artwork in gallery
(define-public (display-artwork (artwork-id (string-ascii 36)) (artwork-data (string-ascii 1024)) (medium-type (string-ascii 64)) (is-private bool))
  (let (
    (curator tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
    (valid-artwork (> (len artwork-data) u0))
    (valid-medium (> (len medium-type) u0))
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    (asserts! valid-artwork ERR-INVALID-ARTWORK)
    (asserts! valid-medium ERR-INVALID-MEDIUM)
    
    (let (
      (existing-piece (map-get? artwork-collection { gallery-owner: curator, artwork-id: artwork-id }))
      (preferences (default-to 
                      { default-access: ACCESS-NONE, track-visits: true, private-by-default: false } 
                      (map-get? gallery-preferences { owner: curator })))
      (should-be-private (if is-private is-private (get private-by-default preferences)))
    )
      (if (is-some existing-piece)
        (begin
          (map-set artwork-collection
            { gallery-owner: curator, artwork-id: artwork-id }
            { 
              artwork-data: artwork-data,
              medium-type: medium-type,
              is-private: should-be-private,
              created-at: (get created-at (unwrap-panic existing-piece)),
              last-modified: block-height
            }
          )
          (record-visit curator artwork-id curator ACTION-MODIFY)
          (ok true)
        )
        (begin
          (map-set artwork-collection
            { gallery-owner: curator, artwork-id: artwork-id }
            { 
              artwork-data: artwork-data,
              medium-type: medium-type,
              is-private: should-be-private,
              created-at: block-height,
              last-modified: block-height
            }
          )
          (record-visit curator artwork-id curator ACTION-DISPLAY)
          (ok true)
        )
      )
    )
  )
)

;; View artwork if authorized
(define-public (view-artwork (gallery-owner principal) (artwork-id (string-ascii 36)))
  (let (
    (visitor tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    
    (let (
      (artwork-piece (map-get? artwork-collection { gallery-owner: gallery-owner, artwork-id: artwork-id }))
    )
      (asserts! (is-some artwork-piece) ERR-ARTWORK-NOT-FOUND)
      (asserts! (has-gallery-access gallery-owner artwork-id visitor ACCESS-VISITOR) ERR-NOT-CURATOR)
      
      (record-visit gallery-owner artwork-id visitor ACTION-VIEW)
      (ok (unwrap-panic artwork-piece))
    )
  )
)

;; Remove artwork from gallery
(define-public (remove-artwork (artwork-id (string-ascii 36)))
  (let (
    (curator tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    
    (let (
      (artwork-piece (map-get? artwork-collection { gallery-owner: curator, artwork-id: artwork-id }))
    )
      (asserts! (is-some artwork-piece) ERR-ARTWORK-NOT-FOUND)
      
      (map-delete artwork-collection { gallery-owner: curator, artwork-id: artwork-id })
      (record-visit curator artwork-id curator ACTION-REMOVE)
      (ok true)
    )
  )
)

;; Grant gallery access
(define-public (grant-gallery-access (artwork-id (string-ascii 36)) (visitor principal) (access-level (string-ascii 10)) (exhibition-end uint) (can-revoke bool))
  (let (
    (curator tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
    (valid-access (is-valid-access-level access-level))
    (current-height block-height)
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    (asserts! valid-access ERR-INVALID-ACCESS-LEVEL)
    (asserts! (or (is-eq exhibition-end u0) (> exhibition-end current-height)) ERR-INVALID-EXHIBITION-TIME)
    
    (let (
      (artwork-piece (map-get? artwork-collection { gallery-owner: curator, artwork-id: artwork-id }))
    )
      (asserts! (is-some artwork-piece) ERR-ARTWORK-NOT-FOUND)
      
      (map-set gallery-access
        { gallery-owner: curator, artwork-id: artwork-id, visitor: visitor }
        {
          access-level: access-level,
          exhibition-end: exhibition-end,
          can-revoke: can-revoke
        }
      )
      
      (record-visit curator artwork-id curator ACTION-INVITE)
      (ok true)
    )
  )
)

;; Restrict gallery access
(define-public (restrict-gallery-access (artwork-id (string-ascii 36)) (visitor principal))
  (let (
    (curator tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    
    (let (
      (access-data (map-get? gallery-access { gallery-owner: curator, artwork-id: artwork-id, visitor: visitor }))
    )
      (asserts! (is-some access-data) ERR-ARTWORK-NOT-FOUND)
      (asserts! (get can-revoke (unwrap-panic access-data)) ERR-NOT-CURATOR)
      
      (map-delete gallery-access { gallery-owner: curator, artwork-id: artwork-id, visitor: visitor })
      (record-visit curator artwork-id curator ACTION-RESTRICT)
      (ok true)
    )
  )
)

;; Check access status
(define-public (check-access-status (gallery-owner principal) (artwork-id (string-ascii 36)) (visitor principal))
  (let (
    (caller tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    
    (let (
      (access-data (map-get? gallery-access { gallery-owner: gallery-owner, artwork-id: artwork-id, visitor: visitor }))
    )
      (asserts! (or (is-eq caller gallery-owner) (is-eq caller visitor)) ERR-NOT-CURATOR)
      
      (ok (if (is-some access-data)
           (let (
             (access (unwrap-panic access-data))
             (current-height block-height)
             (exhibition-end (get exhibition-end access))
             (is-expired (and (> exhibition-end u0) (>= current-height exhibition-end)))
           )
             (if is-expired
               { has-access: false, access-info: access }
               { has-access: true, access-info: access }
             )
           )
           { has-access: false, access-info: 
             {
               access-level: ACCESS-NONE,
               exhibition-end: u0,
               can-revoke: false
             }
           }
         ))
    )
  )
)

;; Get visit history
(define-public (get-visit-history (artwork-id (string-ascii 36)) (start-block uint) (end-block uint))
  (let (
    (curator tx-sender)
    (valid-artwork-id (is-valid-artwork-id artwork-id))
    (valid-range (>= end-block start-block))
  )
    (asserts! valid-artwork-id ERR-INVALID-ARTWORK-ID)
    (asserts! valid-range ERR-INVALID-EXHIBITION-TIME)
    
    (let (
      (artwork-piece (map-get? artwork-collection { gallery-owner: curator, artwork-id: artwork-id }))
    )
      (asserts! (is-some artwork-piece) ERR-NOT-CURATOR)
      (ok { gallery-owner: curator, artwork-id: artwork-id, start-block: start-block, end-block: end-block })
    )
  )
)

;; Get gallery preferences
(define-public (get-gallery-preferences)
  (let (
    (curator tx-sender)
    (preferences (map-get? gallery-preferences { owner: curator }))
  )
    (if (is-some preferences)
      (ok (unwrap-panic preferences))
      (ok { default-access: ACCESS-NONE, track-visits: true, private-by-default: false })
    )
  )
)

;; Update gallery preferences
(define-public (update-gallery-preferences (default-access (string-ascii 10)) (track-visits bool) (private-by-default bool))
  (let (
    (curator tx-sender)
    (valid-access (is-valid-access-level default-access))
  )
    (asserts! valid-access ERR-INVALID-ACCESS-LEVEL)
    
    (let (
      (existing-prefs (map-get? gallery-preferences { owner: curator }))
    )  
      (asserts! (is-some existing-prefs) ERR-ARTWORK-NOT-FOUND)
      
      (map-set gallery-preferences
        { owner: curator }
        { 
          default-access: default-access,
          track-visits: track-visits,
          private-by-default: private-by-default
        }
      )
      
      (ok true)
    )
  )
)