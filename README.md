# Digital Art Gallery Contract

A sophisticated smart contract for managing digital art collections and visitor access permissions on the Stacks blockchain.

## Overview

The Digital Art Gallery Contract enables artists and curators to create secure, permission-based digital galleries where artwork can be displayed with granular access controls. Perfect for digital art exhibitions, private collections, and collaborative artistic projects.

## Features

### Artwork Management
- **Display & Modify**: Upload and update digital artwork with metadata
- **Private Collections**: Control visibility of sensitive or exclusive pieces  
- **Medium Classification**: Categorize artwork by type (digital painting, photography, etc.)
- **Version Control**: Track creation and modification timestamps

### Access Control System
- **Three-Tier Access**: Visitor, Collector, and Curator permission levels
- **Temporary Exhibitions**: Set time-limited access with automatic expiration
- **Revocable Invitations**: Grant and withdraw gallery access as needed
- **Owner Override**: Gallery owners maintain full control over their collections

### Gallery Analytics
- **Visit Tracking**: Monitor who views your artwork and when
- **Activity Logs**: Comprehensive audit trail of all gallery interactions
- **Exhibition History**: Track access patterns over custom time ranges

### Customizable Preferences  
- **Default Settings**: Configure automatic privacy and access levels
- **Audit Controls**: Enable/disable visitor tracking per gallery
- **Privacy Options**: Set collections to private by default

## Quick Start

### Setting Up Your Gallery

```clarity
;; Initialize your gallery preferences
(contract-call? .digital-art-gallery setup-gallery-preferences 
  "visitor"    ;; default access level
  true         ;; track visits
  false)       ;; not private by default
```

### Displaying Artwork

```clarity  
;; Add a new piece to your collection
(contract-call? .digital-art-gallery display-artwork
  "artwork-001"           ;; unique artwork ID
  "base64-encoded-data"   ;; artwork data
  "digital-painting"      ;; medium type
  false)                  ;; not private
```

### Managing Access

```clarity
;; Grant collector access until block 1000000
(contract-call? .digital-art-gallery grant-gallery-access
  "artwork-001"           ;; artwork ID
  'SP1ABC...              ;; visitor address  
  "collector"             ;; access level
  u1000000                ;; exhibition end block
  true)                   ;; can revoke later
```

## Access Levels

| Level | Permissions |
|-------|-------------|
| **Visitor** | View non-private artwork |
| **Collector** | View + access to private pieces |  
| **Curator** | Full access + can modify artwork |

## Contract Functions

### Gallery Management
- `setup-gallery-preferences()` - Initialize gallery settings
- `display-artwork()` - Add/update artwork in gallery
- `view-artwork()` - Access artwork if authorized
- `remove-artwork()` - Delete artwork from collection

### Access Control  
- `grant-gallery-access()` - Invite visitors to your gallery
- `restrict-gallery-access()` - Revoke visitor permissions
- `check-access-status()` - View current access permissions

### Analytics & Settings
- `get-visit-history()` - Retrieve visitor logs 
- `get-gallery-preferences()` - View current settings
- `update-gallery-preferences()` - Modify gallery configuration

## Use Cases

- **Digital Art Exhibitions** - Curate time-limited online exhibitions
- **Private Collections** - Share exclusive artwork with select collectors
- **Collaborative Projects** - Grant multiple artists access to shared galleries
- **Art Sales** - Control buyer access to high-value digital pieces
- **Educational Galleries** - Manage student/teacher access to artistic resources

## Security Features

- Ownership verification for all administrative functions
- Time-based access expiration with automatic enforcement  
- Granular permission system preventing unauthorized access
- Optional audit logging for compliance and analytics
- Revocable permissions with flexible access control

## Getting Started

Deploy the contract to Stacks testnet or mainnet, then use the Stacks CLI or web interface to interact with your digital gallery. The contract is gas-optimized and designed for frequent interactions.

Perfect for artists, galleries, collectors, and anyone looking to create sophisticated digital art experiences on the blockchain.