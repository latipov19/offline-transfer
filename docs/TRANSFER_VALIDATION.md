# Transfer Validation

The app uses protocol version 3. Install the updated app on both devices;
older peers are rejected with a clear "update both devices" message.

## Architecture

File data and control messages travel on separate planes:

- **Data plane (native, Kotlin `TransferEngine` + `SecureStream`).** Each file is
  one Nearby `STREAM` payload made of 1 MiB records sealed with AES-256-GCM
  (`javax.crypto`, hardware accelerated). IV = 8-byte random nonce + record index;
  AAD binds the transfer id, record index and file size, so records cannot be
  reordered, replayed into another file or truncated unnoticed. The stream key is
  derived from the QR session key with HMAC-SHA256.
- **Control plane (Dart `TransferService`).** Small `BYTES` payloads authenticated
  with HMAC-SHA256: hello → batch → init → resume offset → complete (SHA-256) →
  verified, plus pause / resume / cancel / error and 1 s progress acks.

Why: the previous design encrypted 28 KiB chunks with pure-Dart AES-GCM on the UI
isolate, measured at about 1.1 MB/s on a desktop CPU (slower on phones) and
janking the UI. The native codec measures about 80 MB/s seal and 80 MB/s open
on a desktop JVM (`SecureStreamTest`), and Android's Conscrypt uses ARMv8 AES
instructions, so the radio link is the limit, not the CPU.

## Guarantees

- Files are streamed straight from the system document picker's content URI; no
  copy is made before sending, so file size is limited only by storage.
- The receiver writes into `Download/OfflineTransfer/.incoming/<id>.part`, hashing
  as it writes. Every 64 MiB it fsyncs and records a durable checkpoint; on a
  dropped link it checkpoints everything already authenticated.
- Resending the same file (also from History) resumes at the checkpoint; the
  sender re-hashes the prefix so the final SHA-256 covers the whole file.
- A file is only reported as delivered after the receiver's SHA-256 matches the
  sender's and the file was renamed into place. A mismatch discards the partial.
- A read-ahead thread keeps draining the Nearby stream (up to 8 MiB) while records are
  decrypted, written and fsynced, so disk pauses never stall the radio.
- Both phones share their Wi-Fi state; the UI warns when Wi-Fi is off on either phone or when
  throughput stays under 1 MB/s (the link stayed on Bluetooth).
- Free space is checked synchronously before the receiver asks for data, so a
  full phone refuses the file before a single byte moves; the sender is told why.
- Stalls (no progress for 45 s outside a pause) fail instead of hanging.
- A foreground service holds a wake lock and a high-performance Wi-Fi lock and
  shows live progress in the notification.

## Automated Coverage

- `android/`: `./gradlew :app:testDebugUnitTest` runs `SecureStreamTest`
  (round trip, empty file, resume, tampered record, wrong key, truncated stream,
  periodic checkpoints, foreign stream header, invalid offset, cancel unblocking
  a writer on a full pipe, pause, throughput floor).
- `flutter test` runs the protocol suite against an in-memory engine with real
  files: multi-record delivery, batches with empty files and name collisions,
  resume after a dropped link, digest mismatch, missing verification, stalls,
  pause from the receiver, cancel, unverified sender, version mismatch, no space,
  tampered control messages and filename sanitising.

## Manual Check (two Android phones)

1. Turn on Wi-Fi and Bluetooth on both phones (Wi-Fi enables the fast link).
2. Receiver: Receive. Sender: Send → choose a multi-GB video → Continue → scan.
3. Mid-transfer, toggle airplane mode on the receiver, then send again from
   History: the transfer continues from the saved position and ends verified.
