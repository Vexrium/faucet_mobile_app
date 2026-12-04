# Vexrium SCOS v2.3 (Dart) — PC/SC T=0 SegWit Signer & Testnet4 Faucet

> **Dart implementation of the Vexrium SCOS v2.3 workflow for DaVinci SCOS smart cards (`T=0`), featuring P2WPKH Bech32 derivation, BIP143 SegWit signing, `low-S` ECDSA DER normalization, Bitcoin Testnet4 UTXO/broadcast HTTP integration, and 6-language log templates (`FR`, `EN`, `DE`, `IT`, `ES`, `PT`).**

## Highlights

* **Zero External Package Dependencies for Core Logic:** Includes pure Dart implementations of `SHA-256`, `RIPEMD-160` (`HASH160`), Bech32 (`tb1q...`), `low-S` DER normalization (`s <= N / 2`), BIP143 sighash computation, and raw SegWit transaction assembly.

* **Slot Support (`00`–`0F`):** Targets DaVinci SCOS smart card slots `0x00` through `0x0F`, handling PIN verification (`00 20 ...`), public key retrieval (`00 84 06 <slot> 00`), `61 XX` (`GET RESPONSE`), and `64 XX` / `61 XX` signature chunking (`00 86 ...`).

* **Automatic `low-S` Normalization:** Inspects DER-encoded `secp256k1` signatures, checks whether `s > N / 2`, computes `N - s` with `BigInt`, and re-encodes canonical minimal DER bytes.

* **Multi-Language Log Templates:** Supports `FR`, `EN`, `DE`, `IT`, `ES`, and `PT` message sets.

* **Pluggable `PcScTransport` Interface:** Decouples protocol/crypto logic from platform smart card drivers so you can attach a `dart:ffi` bridge to `winscard.dll` (Windows), `PCSC.framework` (macOS), or `libpcsclite` (Linux).

## Repository Contents

| File | Description |
| :--- | :--- |
| `vexrium_scos_faucet.dart` | Dart source implementation (`HASH160`, Bech32, `low-S` DER, BIP143, raw SegWit TX, HTTP client, and `PcScTransport`) |
| `README.md` | Documentation and setup guide for Dart |

## Setup & Running in Dart (Step-by-Step Guide)

### Step 1: Install the Dart SDK

1. Download and install the **Dart SDK** from [dart.dev](https://dart.dev/get-dart).

2. Verify your installation in a terminal or command prompt:

   ```bash
   dart --version
   ```

### Step 2: Get the Source File

1. Clone or download `vexrium_scos_faucet.dart` into a folder on your machine (for example, `vexrium-dart-faucet`).

2. Open a terminal inside that folder.

### Step 3: Run or Compile with `dart`

* **Run directly from source:**

  ```bash
  dart run vexrium_scos_faucet.dart EN
  ```

  *(Pass `FR`, `EN`, `DE`, `IT`, `ES`, or `PT` as the first argument to select the language pack.)*

* **Compile to a standalone native executable:**

  ```bash
  dart compile exe vexrium_scos_faucet.dart -o vexrium_scos_faucet.exe
  ```

  *(On macOS/Linux, omit `.exe` or name the output `vexrium_scos_faucet`.)*

### Step 4: Connect a Live PC/SC (`T=0`) Reader via `PcScTransport`

`DemoPcScTransport` in `vexrium_scos_faucet.dart` is a placeholder so the file runs out of the box without native bindings. To talk to a physical smart card reader:

1. Create a class implementing `PcScTransport` (`connect`, `getAtr`, `transmit`, `disconnect`).

2. Use `dart:ffi` to bind your OS PC/SC library (`winscard.dll` on Windows, `PCSC` on macOS, or `pcsclite` on Linux) and transmit `T=0` APDUs.

3. Pass your transport instance to `VexriumScosController` and call `runFullWorkflow(...)`.

## Disclaimer & Security Notes

* **Testnet4 First:** Network calls in this implementation default to Bitcoin **Testnet4** (`https://mempool.space/testnet4/api/...`). Always verify parameters before interacting with any mainnet endpoint.

* **Live Hardware Testing:** Always test `T=0` APDU exchanges and transaction broadcasts carefully with test coins.