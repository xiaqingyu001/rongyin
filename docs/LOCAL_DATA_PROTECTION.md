# RongYin local data protection and disaster recovery

Status: foundational implementation in progress. This document distinguishes implemented code from planned integration.

## Non-negotiable principles

1. The app must remain useful offline for features whose data is already on the device.
2. Account/profile data must not exist only on the server.
3. A server must never be able to remotely delete or rewrite a user's independent local backup.
4. Music audio files and scenery-image caches are not part of the personal-data archive.
5. Credentials, passwords, access tokens, refresh tokens, and private keys are never included in ordinary backup archives.
6. Restores must authenticate the archive and validate its schema before data is applied.
7. Server recovery must not automatically overwrite local data. Compare revisions and ask the user to resolve conflicts.

## Backup contents

The first archive schema contains only:
- account identifier;
- profile metadata;
- community metadata (for example, friend references, achievement and certification records);
- user preferences;
- music-library metadata references (playlist IDs and favorite track IDs only).

It deliberately excludes:
- imported music/audio bytes;
- downloaded music files;
- scenery images and other disposable caches;
- passwords, session tokens, API keys, or encryption keys.

Do not put local media paths or binary file contents into the archive.

## Implemented foundation

`app/lib/data/local_backup_service.dart` provides:
- versioned JSON envelope;
- AES-256-GCM authenticated encryption;
- a random 256-bit data key stored through the platform secure-storage plugin;
- atomic temporary-file write followed by rename;
- archive listing and bounded retention;
- authenticated restore that fails closed on tampering or unsupported versions;
- a typed data model that stores music references, not audio files.

The default archive location is the app's private application-support directory. This is an initial safety copy, **not yet the independent user-visible File Manager backup requested for the final product**.

## Key portability warning

The current AES-256 data key is stored only in the device secure-storage facility. This protects the archive from being readable as plain text, but it also means the archive is currently restorable only while the original device key remains available. A restore on a different device must fail closed; it must never silently generate a replacement key and pretend that recovery is possible.

Before enabling user-visible export/import as a cross-device backup, implement and review a user-controlled recovery mechanism (for example, a high-entropy recovery key or a carefully designed passphrase-based key-wrapping flow). The recovery secret must never be sent to the server or stored beside the encrypted archive. Provide clear recovery and loss warnings, and test recovery on a clean second device.

## Not yet integrated / required before public release

- The current app has a temporary administrator login only; ordinary user registration and account login do not exist yet.
- Invoke backup creation after a real account registration/login and after important profile changes.
- Add an Android Storage Access Framework and iOS document-picker adapter so the user can select an independent backup folder/document location. Keep the system-granted permission where the platform supports it. Never silently write outside the app sandbox.
- Add a recovery-key or user-controlled recovery method. A key stored only in device secure storage may be unavailable after app-data loss, device replacement, or reinstall; an encrypted archive without its key is not recoverable.
- Add schema migrations, backup health/status UI, restore preview, conflict resolution, and tests for interrupted writes and app upgrades.
- Add server-side backup/snapshot policy, immutable/offline backup copies, audit logs, and restore drills. Client backups do not replace server backups.
- Add an explicit safe-mode policy: isolate remote writes and untrusted responses when an incident is detected; retain local functionality; require fresh authentication after service recovery.
- Add platform-specific integration and device tests on Android and iOS.

## Recovery sequence

1. Isolate the affected service and stop risky writes.
2. Keep the app in local/offline mode for locally available features.
3. Preserve local database and independent encrypted archives.
4. Restore server infrastructure from verified clean backups and rotate/revoke compromised credentials.
5. Require users to authenticate again.
6. Verify archive integrity and schema; show differences between local and server revisions.
7. Let the user confirm a merge or restore. Never silently overwrite newer local data.

## Privacy and retention

- Backups belong to the user and should be exportable, restorable, and deletable by the user.
- The server must not hold a deletion capability for independent device backups.
- Show the last successful backup time and clearly report missing folder permission or failed backup.
- Retain a small number of encrypted local revisions by default; allow the user to change retention.
- Explain that deleting app data, losing the device, or losing the recovery key can still cause data loss unless an independent copy and recovery method exist.