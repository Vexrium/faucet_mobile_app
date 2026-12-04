// Vexrium SCOS v2.3 — Dart PC/SC T=0 SegWit Signer & Testnet4 Faucet
// Pure Dart implementation (zero external dependencies required for core crypto,
// Bech32, BIP143 sighash, low-S DER normalization, raw SegWit TX & HTTP API).
//
// Note on PC/SC (T=0) transport in Dart:
// Dart does not ship a built-in WinSCard/PCSC binding in dart:io.
// Provide a PcScTransport implementation backed by FFI (e.g. winscard.dll on
// Windows, PCSC framework on macOS, libpcsclite on Linux) or a simulated /
// bridge transport to run live APDU sequences against a DaVinci SCOS card.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// ============================================================================
// 1. MULTI-LANGUAGE TEMPLATES (FR default, EN, DE, IT, ES, PT)
// ============================================================================

class LangPack {
  final String uiBanner;
  final String startingWorkflow;
  final String connectingReader;
  final String cardConnected;
  final String pinStatus;
  final String pubKeyRead;
  final String utxoFound;
  final String noUtxo;
  final String lowSNorm;
  final String broadcastSent;
  final String seqComplete;

  const LangPack({
    required this.uiBanner,
    required this.startingWorkflow,
    required this.connectingReader,
    required this.cardConnected,
    required this.pinStatus,
    required this.pubKeyRead,
    required this.utxoFound,
    required this.noUtxo,
    required this.lowSNorm,
    required this.broadcastSent,
    required this.seqComplete,
  });
}

const Map<String, LangPack> kLangPacks = {
  'FR': LangPack(
    uiBanner: '[UI] Slot selectionnable (00..0F) | Auto Complet lance le cycle',
    startingWorkflow: '[GENERAL] Demarrage du flux automatique complet sur slot=',
    connectingReader: '[PC/SC] Connexion au lecteur : ',
    cardConnected: '[SUCCESS] Carte connectee ! (Protocole T=0)',
    pinStatus: '< [RESP] PIN Statut : ',
    pubKeyRead: '[SUCCESS] Cle publique lue (65 octets) : ',
    utxoFound: '[AUTO UTXO] UTXO(s) trouve(s) -> selection du plus eleve : ',
    noUtxo: '[AUTO UTXO] Aucun UTXO trouve sur l adresse.',
    lowSNorm: '[LOW-S] S normalise (N - s) -> nouvelle DER',
    broadcastSent: '[BROADCAST REPONSE] ',
    seqComplete: '[SUCCESS] Sequence APDU executee.',
  ),
  'EN': LangPack(
    uiBanner: '[UI] Selectable slot (00..0F) | Auto Complete starts workflow',
    startingWorkflow: '[GENERAL] Starting full automatic workflow on slot=',
    connectingReader: '[PC/SC] Connecting to reader: ',
    cardConnected: '[SUCCESS] Card connected! (Protocol T=0)',
    pinStatus: '< [RESP] PIN Status: ',
    pubKeyRead: '[SUCCESS] Public key read (65 bytes): ',
    utxoFound: '[AUTO UTXO] UTXO(s) found -> selecting highest: ',
    noUtxo: '[AUTO UTXO] No UTXOs found for address.',
    lowSNorm: '[LOW-S] Normalized S (N - s) -> new DER',
    broadcastSent: '[BROADCAST RESPONSE] ',
    seqComplete: '[SUCCESS] APDU sequence completed.',
  ),
  'DE': LangPack(
    uiBanner: '[UI] Slot waehlbar (00..0F) | Auto Start startet Zyklus',
    connectingReader: '[PC/SC] Verbinde mit Leser: ',
    startingWorkflow: '[GENERAL] Starte automatischen Ablauf auf slot=',
    cardConnected: '[SUCCESS] Karte verbunden! (Protokoll T=0)',
    pinStatus: '< [RESP] PIN Status: ',
    pubKeyRead: '[SUCCESS] Oeffentlicher Schluessel gelesen (65 Bytes): ',
    utxoFound: '[AUTO UTXO] UTXO(s) gefunden -> waehle hoechsten: ',
    noUtxo: '[AUTO UTXO] Keine UTXOs fuer Adresse gefunden.',
    lowSNorm: '[LOW-S] S normalisiert (N - s) -> neue DER',
    broadcastSent: '[BROADCAST ANTWORT] ',
    seqComplete: '[SUCCESS] APDU-Sequenz abgeschlossen.',
  ),
  'IT': LangPack(
    uiBanner: '[UI] Slot selezionabile (00..0F) | Auto Completo avvia il ciclo',
    startingWorkflow: '[GENERAL] Avvio flusso automatico completo su slot=',
    connectingReader: '[PC/SC] Connessione al lettore: ',
    cardConnected: '[SUCCESS] Carta connessa! (Protocollo T=0)',
    pinStatus: '< [RESP] Stato PIN: ',
    pubKeyRead: '[SUCCESS] Chiave pubblica letta (65 byte): ',
    utxoFound: '[AUTO UTXO] UTXO trovati -> selezione maggiore: ',
    noUtxo: '[AUTO UTXO] Nessun UTXO trovato per l indirizzo.',
    lowSNorm: '[LOW-S] S normalizzata (N - s) -> nuova DER',
    broadcastSent: '[RISPOSTA BROADCAST] ',
    seqComplete: '[SUCCESS] Sequenza APDU completata.',
  ),
  'ES': LangPack(
    uiBanner: '[UI] Slot seleccionable (00..0F) | Auto Completo inicia el ciclo',
    startingWorkflow: '[GENERAL] Iniciando flujo automatico completo en slot=',
    connectingReader: '[PC/SC] Conectando al lector: ',
    cardConnected: '[SUCCESS] Tarjeta conectada! (Protocolo T=0)',
    pinStatus: '< [RESP] Estado PIN: ',
    pubKeyRead: '[SUCCESS] Clave publica leida (65 bytes): ',
    utxoFound: '[AUTO UTXO] UTXO(s) encontrados -> seleccionando mayor: ',
    noUtxo: '[AUTO UTXO] No se encontraron UTXOs para la direccion.',
    lowSNorm: '[LOW-S] S normalizada (N - s) -> nueva DER',
    broadcastSent: '[RESPUESTA BROADCAST] ',
    seqComplete: '[SUCCESS] Secuencia APDU completada.',
  ),
  'PT': LangPack(
    uiBanner: '[UI] Slot selecionavel (00..0F) | Auto Completo inicia o ciclo',
    startingWorkflow: '[GENERAL] Iniciando fluxo automatico completo no slot=',
    connectingReader: '[PC/SC] Conectando ao leitor: ',
    cardConnected: '[SUCCESS] Cartao conectado! (Protocolo T=0)',
    pinStatus: '< [RESP] Status PIN: ',
    pubKeyRead: '[SUCCESS] Chave publica lida (65 bytes): ',
    utxoFound: '[AUTO UTXO] UTXO(s) encontrados -> selecionando maior: ',
    noUtxo: '[AUTO UTXO] Nenhum UTXO encontrado para o endereco.',
    lowSNorm: '[LOW-S] S normalizado (N - s) -> nova DER',
    broadcastSent: '[RESPOSTA BROADCAST] ',
    seqComplete: '[SUCCESS] Sequencia APDU concluida.',
  ),
};

// ============================================================================
// 2. HEX & BYTE HELPERS
// ============================================================================

String toHex(List<int> bytes, {bool upper = true, bool spaced = false}) {
  final sb = StringBuffer();
  for (var i = 0; i < bytes.length; i++) {
    if (spaced && i > 0) sb.write(' ');
    final h = (bytes[i] & 0xff).toRadixString(16).padLeft(2, '0');
    sb.write(upper ? h.toUpperCase() : h.toLowerCase());
  }
  return sb.toString();
}

Uint8List fromHex(String hex) {
  final clean = hex.replaceAll(RegExp(r'\s+'), '');
  if (clean.length.isOdd) {
    throw FormatException('Invalid odd-length hex string: $clean');
  }
  final out = Uint8List(clean.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

Uint8List uint32Le(int value) {
  final bd = ByteData(4)..setUint32(0, value, Endian.little);
  return bd.buffer.asUint8List();
}

Uint8List uint64Le(int value) {
  final bd = ByteData(8)..setUint64(0, value, Endian.little);
  return bd.buffer.asUint8List();
}

Uint8List concatBytes(List<List<int>> parts) {
  var total = 0;
  for (final p in parts) {
    total += p.length;
  }
  final out = Uint8List(total);
  var offset = 0;
  for (final p in parts) {
    out.setRange(offset, offset + p.length, p);
    offset += p.length;
  }
  return out;
}

// ============================================================================
// 3. SHA-256 & RIPEMD-160 (PURE DART IMPLEMENTATIONS)
// ============================================================================

const List<int> _kSha256 = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

int _rotr32(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xffffffff;

Uint8List sha256(List<int> data) {
  final bitLen = data.length * 8;
  final padLen = ((56 - ((data.length + 1) % 64)) + 64) % 64;
  final msg = Uint8List(data.length + 1 + padLen + 8);
  msg.setRange(0, data.length, data);
  msg[data.length] = 0x80;
  for (var i = 0; i < 8; i++) {
    msg[msg.length - 1 - i] = (bitLen >>> (i * 8)) & 0xff;
  }

  var h0 = 0x6a09e667;
  var h1 = 0xbb67ae85;
  var h2 = 0x3c6ef372;
  var h3 = 0xa54ff53a;
  var h4 = 0x510e527f;
  var h5 = 0x9b05688c;
  var h6 = 0x1f83d9ab;
  var h7 = 0x5be0cd19;

  final w = Uint32List(64);
  for (var offset = 0; offset < msg.length; offset += 64) {
    for (var i = 0; i < 16; i++) {
      final idx = offset + i * 4;
      w[i] = ((msg[idx] << 24) | (msg[idx + 1] << 16) | (msg[idx + 2] << 8) | msg[idx + 3]) & 0xffffffff;
    }
    for (var i = 16; i < 64; i++) {
      final s0 = _rotr32(w[i - 15], 7) ^ _rotr32(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final s1 = _rotr32(w[i - 2], 17) ^ _rotr32(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }

    var a = h0;
    var b = h1;
    var c = h2;
    var d = h3;
    var e = h4;
    var f = h5;
    var g = h6;
    var h = h7;

    for (var i = 0; i < 64; i++) {
      final S1 = _rotr32(e, 6) ^ _rotr32(e, 11) ^ _rotr32(e, 25);
      final ch = (e & f) ^ ((~e) & g);
      final temp1 = (h + S1 + ch + _kSha256[i] + w[i]) & 0xffffffff;
      final S0 = _rotr32(a, 2) ^ _rotr32(a, 13) ^ _rotr32(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (S0 + maj) & 0xffffffff;

      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }

    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }

  final out = Uint8List(32);
  final bd = ByteData.view(out.buffer);
  bd.setUint32(0, h0, Endian.big);
  bd.setUint32(4, h1, Endian.big);
  bd.setUint32(8, h2, Endian.big);
  bd.setUint32(12, h3, Endian.big);
  bd.setUint32(16, h4, Endian.big);
  bd.setUint32(20, h5, Endian.big);
  bd.setUint32(24, h6, Endian.big);
  bd.setUint32(28, h7, Endian.big);
  return out;
}

Uint8List hash256(List<int> data) => sha256(sha256(data));

const List<int> _rIdx = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
  7, 4, 13, 1, 10, 6, 15, 3, 12, 0, 9, 5, 2, 14, 11, 8,
  3, 10, 14, 4, 9, 15, 8, 1, 2, 7, 0, 6, 13, 11, 5, 12,
  1, 9, 11, 10, 0, 8, 12, 4, 13, 3, 7, 15, 14, 5, 6, 2,
  4, 0, 5, 9, 7, 12, 2, 10, 14, 1, 3, 8, 11, 6, 15, 13,
];

const List<int> _rPrimeIdx = [
  5, 14, 7, 0, 9, 2, 11, 4, 13, 6, 15, 8, 1, 10, 3, 12,
  6, 11, 3, 7, 0, 13, 5, 10, 14, 15, 8, 12, 4, 9, 1, 2,
  15, 5, 1, 3, 7, 14, 6, 9, 11, 8, 12, 2, 10, 0, 4, 13,
  8, 6, 4, 1, 3, 11, 15, 0, 5, 12, 2, 13, 9, 7, 10, 14,
  12, 15, 10, 4, 1, 5, 8, 7, 6, 2, 13, 14, 0, 3, 9, 11,
];

const List<int> _rShift = [
  11, 14, 15, 12, 5, 8, 7, 9, 11, 13, 14, 15, 6, 7, 9, 8,
  7, 6, 8, 13, 11, 9, 7, 15, 7, 12, 15, 9, 11, 7, 13, 12,
  11, 13, 6, 7, 14, 9, 13, 15, 14, 8, 13, 6, 5, 12, 7, 5,
  11, 12, 14, 15, 14, 15, 9, 8, 9, 14, 5, 6, 8, 6, 5, 12,
  9, 15, 5, 11, 6, 8, 13, 12, 5, 12, 13, 14, 11, 8, 5, 6,
];

const List<int> _rPrimeShift = [
  8, 9, 9, 11, 13, 15, 15, 5, 7, 7, 8, 11, 14, 14, 12, 6,
  9, 13, 15, 7, 12, 8, 9, 11, 7, 7, 12, 7, 6, 15, 13, 11,
  9, 7, 15, 11, 8, 6, 6, 14, 12, 13, 5, 14, 13, 13, 7, 5,
  15, 5, 8, 11, 14, 14, 6, 14, 6, 9, 12, 9, 12, 5, 15, 8,
  8, 5, 12, 9, 12, 5, 14, 6, 8, 13, 6, 5, 15, 13, 11, 11,
];

int _rotl32(int x, int n) => ((x << n) | (x >>> (32 - n))) & 0xffffffff;

Uint8List ripemd160(List<int> data) {
  final bitLen = data.length * 8;
  final padLen = ((56 - ((data.length + 1) % 64)) + 64) % 64;
  final msg = Uint8List(data.length + 1 + padLen + 8);
  msg.setRange(0, data.length, data);
  msg[data.length] = 0x80;
  for (var i = 0; i < 8; i++) {
    msg[msg.length - 8 + i] = (bitLen >>> (i * 8)) & 0xff;
  }

  var h0 = 0x67452301;
  var h1 = 0xefcdab89;
  var h2 = 0x98badcfe;
  var h3 = 0x10325476;
  var h4 = 0xc3d2e1f0;

  final x = Uint32List(16);
  for (var offset = 0; offset < msg.length; offset += 64) {
    for (var i = 0; i < 16; i++) {
      final idx = offset + i * 4;
      x[i] = (msg[idx] | (msg[idx + 1] << 8) | (msg[idx + 2] << 16) | (msg[idx + 3] << 24)) & 0xffffffff;
    }

    var al = h0;
    var bl = h1;
    var cl = h2;
    var dl = h3;
    var el = h4;

    var ar = h0;
    var br = h1;
    var cr = h2;
    var dr = h3;
    var er = h4;

    for (var j = 0; j < 80; j++) {
      final round = j ~/ 16;
      int fl;
      int kl;
      if (round == 0) {
        fl = bl ^ cl ^ dl;
        kl = 0x00000000;
      } else if (round == 1) {
        fl = (bl & cl) | ((~bl) & dl);
        kl = 0x5a827999;
      } else if (round == 2) {
        fl = (bl | (~cl)) ^ dl;
        kl = 0x6ed9eba1;
      } else if (round == 3) {
        fl = (bl & dl) | (cl & (~dl));
        kl = 0x8f1bbcdc;
      } else {
        fl = bl ^ (cl | (~dl));
        kl = 0xa953fd4e;
      }

      final tl = (_rotl32((al + fl + x[_rIdx[j]] + kl) & 0xffffffff, _rShift[j]) + el) & 0xffffffff;
      al = el;
      el = dl;
      dl = _rotl32(cl, 10);
      cl = bl;
      bl = tl;

      final pRound = 4 - round;
      int fr;
      int kr;
      if (pRound == 4) {
        fr = br ^ (cr | (~dr));
        kr = 0x50a28be6;
      } else if (pRound == 3) {
        fr = (br & dr) | (cr & (~dr));
        kr = 0x5c4dd124;
      } else if (pRound == 2) {
        fr = (br | (~cr)) ^ dr;
        kr = 0x6d703ef3;
      } else if (pRound == 1) {
        fr = (br & cr) | ((~br) & dr);
        kr = 0x7a6d76e9;
      } else {
        fr = br ^ cr ^ dr;
        kr = 0x00000000;
      }

      final tr = (_rotl32((ar + fr + x[_rPrimeIdx[j]] + kr) & 0xffffffff, _rPrimeShift[j]) + er) & 0xffffffff;
      ar = er;
      er = dr;
      dr = _rotl32(cr, 10);
      cr = br;
      br = tr;
    }

    final t = (h1 + cl + dr) & 0xffffffff;
    h1 = (h2 + dl + er) & 0xffffffff;
    h2 = (h3 + el + ar) & 0xffffffff;
    h3 = (h4 + al + br) & 0xffffffff;
    h4 = (h0 + bl + cr) & 0xffffffff;
    h0 = t;
  }

  final out = Uint8List(20);
  final bd = ByteData.view(out.buffer);
  bd.setUint32(0, h0, Endian.little);
  bd.setUint32(4, h1, Endian.little);
  bd.setUint32(8, h2, Endian.little);
  bd.setUint32(12, h3, Endian.little);
  bd.setUint32(16, h4, Endian.little);
  return out;
}

Uint8List hash160(List<int> data) => ripemd160(sha256(data));

// ============================================================================
// 4. KEY COMPRESSION & BECH32 P2WPKH ENCODING (BIP173 / BIP350)
// ============================================================================

Uint8List compressPubKey65To33(List<int> pub65) {
  if (pub65.length != 65 || pub65[0] != 0x04) {
    throw ArgumentError('Expected uncompressed 65-byte key starting with 0x04');
  }
  final out = Uint8List(33);
  final yLsb = pub65[64] & 1;
  out[0] = (yLsb == 0) ? 0x02 : 0x03;
  out.setRange(1, 33, pub65.sublist(1, 33));
  return out;
}

const String _bech32Charset = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';

List<int> _convertBits(List<int> data, int fromBits, int toBits, {required bool pad}) {
  var acc = 0;
  var bits = 0;
  final ret = <int>[];
  final maxv = (1 << toBits) - 1;
  for (final value in data) {
    if (value < 0 || (value >> fromBits) != 0) {
      throw ArgumentError('Invalid value in _convertBits: $value');
    }
    acc = (acc << fromBits) | value;
    bits += fromBits;
    while (bits >= toBits) {
      bits -= toBits;
      ret.add((acc >> bits) & maxv);
    }
  }
  if (pad) {
    if (bits > 0) {
      ret.add((acc << (toBits - bits)) & maxv);
    }
  } else if (bits >= fromBits || ((acc << (toBits - bits)) & maxv) != 0) {
    throw ArgumentError('Invalid padding in _convertBits');
  }
  return ret;
}

List<int> _hrpExpand(String hrp) {
  final ret = <int>[];
  for (var i = 0; i < hrp.length; i++) {
    ret.add(hrp.codeUnitAt(i) >> 5);
  }
  ret.add(0);
  for (var i = 0; i < hrp.length; i++) {
    ret.add(hrp.codeUnitAt(i) & 31);
  }
  return ret;
}

int _bech32Polymod(List<int> values) {
  const gen = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3];
  var chk = 1;
  for (final v in values) {
    final b = chk >> 25;
    chk = ((chk & 0x1ffffff) << 5) ^ v;
    for (var i = 0; i < 5; i++) {
      if (((b >> i) & 1) != 0) {
        chk ^= gen[i];
      }
    }
  }
  return chk;
}

String encodeBech32P2wpkh(String hrp, List<int> pubKeyHash20) {
  if (pubKeyHash20.length != 20) {
    throw ArgumentError('P2WPKH witness program must be 20 bytes');
  }
  final data = <int>[0, ..._convertBits(pubKeyHash20, 8, 5, pad: true)];
  final polymod = _bech32Polymod([..._hrpExpand(hrp), ...data, 0, 0, 0, 0, 0, 0]) ^ 1;
  final checksum = <int>[];
  for (var i = 0; i < 6; i++) {
    checksum.add((polymod >> (5 * (5 - i))) & 31);
  }
  final combined = [...data, ...checksum];
  final sb = StringBuffer('${hrp}1');
  for (final d in combined) {
    sb.write(_bech32Charset[d]);
  }
  return sb.toString();
}

Uint8List p2wpkhScriptPubKey(List<int> pubKeyHash20) {
  return concatBytes([
    [0x00, 0x14],
    pubKeyHash20,
  ]);
}

// ============================================================================
// 5. LOW-S NORMALIZATION & DER RE-ENCODING (SECP256K1)
// ============================================================================

final BigInt kSecp256k1N = BigInt.parse(
  'fffffffffffffffffffffffffffffffebaaedce6af48a03bbfd25e8cd0364141',
  radix: 16,
);

final BigInt kSecp256k1HalfN = kSecp256k1N >> 1;

BigInt _bytesToBigInt(List<int> bytes) {
  var result = BigInt.zero;
  for (final b in bytes) {
    result = (result << 8) | BigInt.from(b & 0xff);
  }
  return result;
}

Uint8List _bigIntToMinimalSignedBytes(BigInt value) {
  if (value <= BigInt.zero) {
    throw ArgumentError('DER integer must be positive');
  }
  var hex = value.toRadixString(16);
  if (hex.length.isOdd) hex = '0$hex';
  final raw = fromHex(hex);
  if ((raw[0] & 0x80) != 0) {
    return concatBytes([
      [0x00],
      raw,
    ]);
  }
  return raw;
}

Uint8List extractDerFromCardResponse(List<int> resp) {
  // Handle optional leading length byte (e.g. 00 46 30 44 ...) or trailing SW1 SW2 (90 00)
  var bytes = Uint8List.fromList(resp);
  if (bytes.length >= 2) {
    final tail0 = bytes[bytes.length - 2];
    final tail1 = bytes[bytes.length - 1];
    if (tail0 == 0x90 && tail1 == 0x00) {
      bytes = bytes.sublist(0, bytes.length - 2);
    }
  }
  final idx = bytes.indexOf(0x30);
  if (idx < 0 || idx + 2 > bytes.length) {
    throw FormatException('DER sequence tag 0x30 not found in response');
  }
  return bytes.sublist(idx);
}

class LowSResult {
  final Uint8List der;
  final bool normalized;
  const LowSResult({required this.der, required this.normalized});
}

LowSResult normalizeDerLowS(List<int> rawDer) {
  final der = extractDerFromCardResponse(rawDer);
  if (der.length < 6 || der[0] != 0x30) {
    throw FormatException('Invalid DER header');
  }
  final seqLen = der[1];
  if (seqLen + 2 != der.length) {
    throw FormatException('DER length mismatch: expected ${seqLen + 2}, got ${der.length}');
  }

  var pos = 2;
  if (der[pos] != 0x02) throw FormatException('Expected 0x02 integer tag for R');
  final rLen = der[pos + 1];
  pos += 2;
  if (pos + rLen > der.length) throw FormatException('R length out of bounds');
  final rBytes = der.sublist(pos, pos + rLen);
  pos += rLen;

  if (pos + 2 > der.length || der[pos] != 0x02) {
    throw FormatException('Expected 0x02 integer tag for S');
  }
  final sLen = der[pos + 1];
  pos += 2;
  if (pos + sLen != der.length) throw FormatException('S length mismatch');
  final sBytes = der.sublist(pos, pos + sLen);

  var sVal = _bytesToBigInt(sBytes);
  var normalized = false;
  if (sVal > kSecp256k1HalfN) {
    sVal = kSecp256k1N - sVal;
    normalized = true;
  }

  final encR = _bigIntToMinimalSignedBytes(_bytesToBigInt(rBytes));
  final encS = _bigIntToMinimalSignedBytes(sVal);

  final body = concatBytes([
    [0x02, encR.length],
    encR,
    [0x02, encS.length],
    encS,
  ]);

  final out = concatBytes([
    [0x30, body.length],
    body,
  ]);

  return LowSResult(der: out, normalized: normalized);
}

// ============================================================================
// 6. BIP143 SEGWIT SIGHASH & RAW TRANSACTION BUILDER
// ============================================================================

class UtxoItem {
  final String txid;
  final int vout;
  final int value;
  final bool confirmed;

  const UtxoItem({
    required this.txid,
    required this.vout,
    required this.value,
    required this.confirmed,
  });

  factory UtxoItem.fromJson(Map<String, dynamic> json) {
    final status = json['status'] as Map<String, dynamic>?;
    return UtxoItem(
      txid: json['txid'] as String,
      vout: (json['vout'] as num).toInt(),
      value: (json['value'] as num).toInt(),
      confirmed: status?['confirmed'] == true,
    );
  }
}

String? decodeBech32P2wpkhHashHex(String address) {
  final sep = address.lastIndexOf('1');
  if (sep <= 0) return null;
  final dataPart = address.substring(sep + 1).toLowerCase();
  if (dataPart.length < 7) return null;
  final values = <int>[];
  for (var i = 0; i < dataPart.length; i++) {
    final idx = _bech32Charset.indexOf(dataPart[i]);
    if (idx < 0) return null;
    values.add(idx);
  }
  final payload = values.sublist(0, values.length - 6);
  if (payload.isEmpty || payload[0] != 0) return null;
  final decoded = _convertBits(payload.sublist(1), 5, 8, pad: false);
  if (decoded.length != 20) return null;
  return toHex(decoded, upper: true);
}

Uint8List computeBip143SegwitSighash({
  required int version,
  required String prevTxidHex,
  required int prevVout,
  required int inputValueSats,
  required List<int> pubKeyHash20,
  required String destAddress,
  required int sendAmountSats,
  int sequence = 0xfffffffd,
  int sighashType = 0x01, // SIGHASH_ALL
}) {
  final prevTxidLe = Uint8List.fromList(fromHex(prevTxidHex).reversed.toList());
  final outpoint = concatBytes([prevTxidLe, uint32Le(prevVout)]);

  final hashPrevouts = hash256(outpoint);
  final hashSequence = hash256(uint32Le(sequence));

  final destHashHex = decodeBech32P2wpkhHashHex(destAddress);
  if (destHashHex == null) {
    throw ArgumentError('Unsupported destination address format: $destAddress');
  }
  final outScript = p2wpkhScriptPubKey(fromHex(destHashHex));
  final txOut = concatBytes([
    uint64Le(sendAmountSats),
    [outScript.length],
    outScript,
  ]);
  final hashOutputs = hash256(txOut);

  // Standard P2WPKH scriptCode: 0x19 0x76 0xa9 0x14 <20-byte hash> 0x88 0xac
  final scriptCode = concatBytes([
    [0x19, 0x76, 0xa9, 0x14],
    pubKeyHash20,
    [0x88, 0xac],
  ]);

  final preimage = concatBytes([
    uint32Le(version),
    hashPrevouts,
    hashSequence,
    outpoint,
    scriptCode,
    uint64Le(inputValueSats),
    uint32Le(sequence),
    hashOutputs,
    uint32Le(0), // nLockTime = 0
    uint32Le(sighashType),
  ]);

  return hash256(preimage);
}

Uint8List buildRawSegwitTx({
  required int version,
  required String prevTxidHex,
  required int prevVout,
  required String destAddress,
  required int sendAmountSats,
  required List<int> derSignature,
  required List<int> compressedPubKey33,
  int sequence = 0xfffffffd,
  int sighashType = 0x01,
}) {
  final prevTxidLe = Uint8List.fromList(fromHex(prevTxidHex).reversed.toList());
  final destHashHex = decodeBech32P2wpkhHashHex(destAddress);
  if (destHashHex == null) {
    throw ArgumentError('Unsupported destination address format: $destAddress');
  }
  final outScript = p2wpkhScriptPubKey(fromHex(destHashHex));

  final sigWithHashType = concatBytes([
    derSignature,
    [sighashType],
  ]);

  return concatBytes([
    uint32Le(version),
    [0x00, 0x01], // SegWit marker & flag
    [0x01], // vin count = 1
    prevTxidLe,
    uint32Le(prevVout),
    [0x00], // empty scriptSig for native SegWit
    uint32Le(sequence),
    [0x01], // vout count = 1
    uint64Le(sendAmountSats),
    [outScript.length],
    outScript,
    [0x02], // witness stack items = 2
    [sigWithHashType.length],
    sigWithHashType,
    [compressedPubKey33.length],
    compressedPubKey33,
    uint32Le(0), // nLockTime = 0
  ]);
}

// ============================================================================
// 7. PC/SC (T=0) TRANSPORT ABSTRACTION & SCOS WORKFLOW CONTROLLER
// ============================================================================

abstract class PcScTransport {
  Future<void> connect(String readerName);
  Future<Uint8List> getAtr();
  Future<Uint8List> transmit(List<int> apdu);
  Future<void> disconnect();
}

class VexriumScosController {
  final PcScTransport transport;
  final void Function(String line) log;
  String langCode;

  VexriumScosController({
    required this.transport,
    required this.log,
    this.langCode = 'FR',
  });

  LangPack get _lp => kLangPacks[langCode] ?? kLangPacks['EN']!;

  void setLanguage(String code) {
    final upper = code.toUpperCase();
    if (kLangPacks.containsKey(upper)) {
      langCode = upper;
      log('[UI] Selected language: $langCode');
    }
  }

  Future<Uint8List> transmitWithGetResponse(List<int> apdu, {String? label}) async {
    if (label != null) log('> [$label] ${toHex(apdu, spaced: true)}');
    log('> [SEND] ${toHex(apdu, spaced: true)}');
    var resp = await transport.transmit(apdu);
    while (resp.length == 2 && resp[0] == 0x61) {
      final le = resp[1];
      final getResp = <int>[0x00, 0xc0, 0x00, 0x00, le];
      log('> [AUTO GET RESPONSE] ${toHex(getResp, spaced: true)}');
      log('> [SEND] ${toHex(getResp, spaced: true)}');
      resp = await transport.transmit(getResp);
    }
    log('< [RESP] ${toHex(resp, spaced: true)}');
    return resp;
  }

  Future<List<UtxoItem>> fetchTestnet4Utxos(String address) async {
    final url = Uri.parse('https://mempool.space/testnet4/api/address/$address/utxo');
    log('> [HTTPS GET] mempool.space/testnet4/api/address/$address/utxo');
    final client = HttpClient();
    try {
      final req = await client.getUrl(url);
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      log('[UTXO] Response (${body.length} bytes): $body');
      final decoded = jsonDecode(body) as List<dynamic>;
      return decoded.map((e) => UtxoItem.fromJson(e as Map<String, dynamic>)).toList();
    } finally {
      client.close();
    }
  }

  Future<String> broadcastRawTx(String rawHex, {String endpoint = 'https://mempool.space/testnet4/api/tx'}) async {
    final uri = Uri.parse(endpoint);
    log('> [HTTPS POST] ${uri.host}${uri.path}');
    final client = HttpClient();
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
      req.write(rawHex);
      final res = await req.close();
      final body = (await res.transform(utf8.decoder).join()).trim();
      log('${_lp.broadcastSent}$body');
      return body;
    } finally {
      client.close();
    }
  }

  Future<void> runFullWorkflow({
    required String readerName,
    required int slot, // 0x00 .. 0x0F
    required String pinAscii,
    required int feeSats,
    bool broadcast = false,
  }) async {
    if (slot < 0x00 || slot > 0x0F) {
      throw ArgumentError('Slot must be between 0x00 and 0x0F');
    }
    final slotHex = slot.toRadixString(16).padLeft(2, '0').toUpperCase();
    log(_lp.uiBanner);
    log('${_lp.startingWorkflow}$slotHex...');
    log('${_lp.connectingReader}$readerName');

    await transport.connect(readerName);
    log(_lp.cardConnected);

    final atr = await transport.getAtr();
    log('< [ATR] ${toHex(atr, spaced: true)}');

    // Verify PIN: 00 20 00 00 <len> <pin bytes>
    final pinBytes = ascii.encode(pinAscii);
    final verifyPinApdu = <int>[0x00, 0x20, 0x00, 0x00, pinBytes.length, ...pinBytes];
    final pinResp = await transmitWithGetResponse(verifyPinApdu);
    if (pinResp.length >= 2) {
      final sw = '${pinResp[pinResp.length - 2].toRadixString(16).padLeft(2, '0').toUpperCase()} '
          '${pinResp[pinResp.length - 1].toRadixString(16).padLeft(2, '0').toUpperCase()}';
      log('${_lp.pinStatus}$sw');
    }

    // Read Public Key for slot: 00 84 06 <slot> 00
    final getPubApdu = <int>[0x00, 0x84, 0x06, slot & 0x0f, 0x00];
    final pubResp = await transmitWithGetResponse(getPubApdu, label: 'GET PUBKEY slot=$slotHex');

    final pub65Start = pubResp.indexOf(0x04);
    if (pub65Start < 0 || pub65Start + 65 > pubResp.length) {
      throw StateError('Failed to locate 65-byte uncompressed public key in APDU response');
    }
    final pub65 = pubResp.sublist(pub65Start, pub65Start + 65);
    log('${_lp.pubKeyRead}${toHex(pub65)}');

    final comp33 = compressPubKey65To33(pub65);
    final h160 = hash160(comp33);
    log('[DBG KEY slot=$slotHex] Comp33=${toHex(comp33)} | HASH160=${toHex(h160)}');

    final address = encodeBech32P2wpkh('tb', h160);
    log('[AUTO ADDR slot=$slotHex] P2WPKH (tb): $address');

    final utxos = await fetchTestnet4Utxos(address);
    if (utxos.isEmpty) {
      log(_lp.noUtxo);
      return;
    }

    utxos.sort((a, b) => b.value.compareTo(a.value));
    final chosen = utxos.first;
    log('${_lp.utxoFound}${chosen.txid}:${chosen.vout} (${chosen.value} sats)');

    final sendSats = chosen.value - feeSats;
    if (sendSats <= 0) {
      throw StateError('UTXO value (${chosen.value}) is not greater than fee ($feeSats)');
    }

    log('[AUTO IN/OUT] Destination = $address');
    log('[AUTO IN/OUT] Adjusted amount = $sendSats sats (UTXO ${chosen.value} - Fee $feeSats)');
    log('[TX PLAN slot=$slotHex] Input=${chosen.value} sats | Send=$sendSats sats | Fee=$feeSats sats | Change=0 sats (none)');

    final sighash = computeBip143SegwitSighash(
      version: 2,
      prevTxidHex: chosen.txid,
      prevVout: chosen.vout,
      inputValueSats: chosen.value,
      pubKeyHash20: h160,
      destAddress: address,
      sendAmountSats: sendSats,
    );
    log('[AUTO SIGHASH BIP143 slot=$slotHex] ${toHex(sighash)}');

    // Sign 32-byte digest: 00 80 00 00 20 <32-byte digest>
    final signApdu = <int>[0x00, 0x80, 0x00, 0x00, 0x20, ...sighash];
    log('[SIGN slot=$slotHex] Sending 32B digest (00 80 00 00 20)...');
    log('> [SEND] ${toHex(signApdu, spaced: true)}');
    var sigResp = await transport.transmit(signApdu);

    final sigBuf = <int>[];
    var chunkIdx = 1;
    while (sigResp.length == 2 && (sigResp[0] == 0x64 || sigResp[0] == 0x61)) {
      final chunkLen = sigResp[1];
      final chunkCmd = <int>[0x00, 0x86, 0x00, 0x00, chunkLen];
      log('> [AUTO-CHUNK #$chunkIdx slot=$slotHex] ${toHex(chunkCmd, spaced: true)}');
      log('> [SEND] ${toHex(chunkCmd, spaced: true)}');
      sigResp = await transport.transmit(chunkCmd);
      chunkIdx++;
      if (sigResp.length >= 2) {
        sigBuf.addAll(sigResp.sublist(0, sigResp.length - 2));
      }
    }
    if (sigBuf.isEmpty && sigResp.length > 2) {
      sigBuf.addAll(sigResp.sublist(0, sigResp.length - 2));
    }
    log('[DBG SIG BUFFER slot=$slotHex] ${sigBuf.length} bytes: ${toHex(sigBuf)}');

    final lowS = normalizeDerLowS(sigBuf);
    if (lowS.normalized) {
      log('${_lp.lowSNorm} (${lowS.der.length} bytes)');
    }
    log('[SIG DER HEX slot=$slotHex] ${toHex(lowS.der)}');

    final rawTx = buildRawSegwitTx(
      version: 2,
      prevTxidHex: chosen.txid,
      prevVout: chosen.vout,
      destAddress: address,
      sendAmountSats: sendSats,
      derSignature: lowS.der,
      compressedPubKey33: comp33,
    );
    final rawTxHex = toHex(rawTx);
    log('[RAW SEGWIT TX HEX slot=$slotHex] $rawTxHex');

    if (broadcast) {
      await broadcastRawTx(rawTxHex);
    }
    log(_lp.seqComplete);
  }
}

// Example usage entry point (replace DemoPcScTransport with your FFI/PCSC bridge).
class DemoPcScTransport implements PcScTransport {
  @override
  Future<void> connect(String readerName) async {}

  @override
  Future<Uint8List> getAtr() async => fromHex('3B17961F9465B8ACF9BD');

  @override
  Future<Uint8List> transmit(List<int> apdu) async {
    throw UnimplementedError('Connect a real FFI PC/SC T=0 bridge to transmit APDUs');
  }

  @override
  Future<void> disconnect() async {}
}

Future<void> main(List<String> args) async {
  final lang = args.isNotEmpty ? args.first : 'EN';
  final controller = VexriumScosController(
    transport: DemoPcScTransport(),
    log: stdout.writeln,
    langCode: lang,
  );
  stdout.writeln(
    'Vexrium SCOS v2.3 (Dart) ready [lang=${controller.langCode}]. '
    'Implement PcScTransport via FFI to communicate with a live T=0 smart card.',
  );
}