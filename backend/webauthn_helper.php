<?php
// Minimal WebAuthn verification (attestation "none"; ES256 and RS256). No dependencies.
function wa_b64e($b) { return rtrim(strtr(base64_encode($b), '+/', '-_'), '='); }
function wa_b64d($s) {
    $b = is_string($s) ? base64_decode(strtr($s, '-_', '+/'), true) : false;
    if ($b === false || strlen($b) > 16384) throw new RuntimeException('base64');
    return $b;
}
function wa_take($d, &$i, $n) {
    if ($n < 0 || $i + $n > strlen($d)) throw new RuntimeException('short data');
    $v = (string) substr($d, $i, $n); $i += $n; return $v;
}
function wa_cbor($d, &$i, $depth = 0) {
    if ($depth > 8) throw new RuntimeException('cbor depth');
    $b = ord(wa_take($d, $i, 1)); $major = $b >> 5; $n = $b & 31;
    if ($n > 26) throw new RuntimeException('cbor length');
    if ($n >= 24) { $raw = wa_take($d, $i, 1 << ($n - 24)); $n = hexdec(bin2hex($raw)); }
    if ($major === 0) return $n;
    if ($major === 1) return -1 - $n;
    if ($major === 2 || $major === 3) return wa_take($d, $i, $n);
    if ($major === 4 || $major === 5) {
        if ($n > 64) throw new RuntimeException('cbor size');
        $out = [];
        for ($k = 0; $k < $n; $k++) {
            if ($major === 4) { $out[] = wa_cbor($d, $i, $depth + 1); continue; }
            $key = wa_cbor($d, $i, $depth + 1);
            if (!is_int($key) && !is_string($key)) throw new RuntimeException('cbor key');
            $out[$key] = wa_cbor($d, $i, $depth + 1);
        }
        return $out;
    }
    if ($major === 7 && $n >= 20 && $n <= 22) return $n === 22 ? null : $n === 21;
    throw new RuntimeException('cbor type');
}
function wa_tlv($tag, $v) {
    $l = strlen($v); $b = ltrim(pack('N', $l), "\0");
    return chr($tag) . ($l < 128 ? chr($l) : chr(0x80 | strlen($b)) . $b) . $v;
}
function wa_uint($v) {
    $v = ltrim($v, "\0");
    if ($v === '' || (ord($v[0]) & 0x80)) $v = "\0" . $v;
    return wa_tlv(2, $v);
}
function wa_cosePem($k) {
    if (($k[1] ?? 0) === 2 && ($k[3] ?? 0) === -7 && ($k[-1] ?? 0) === 1 && strlen($k[-2] ?? '') === 32 && strlen($k[-3] ?? '') === 32) {
        $der = hex2bin('3059301306072a8648ce3d020106082a8648ce3d03010703420004') . $k[-2] . $k[-3];
    } elseif (($k[1] ?? 0) === 3 && ($k[3] ?? 0) === -257 && strlen($k[-1] ?? '') >= 256 && !empty($k[-2])) {
        $rsa = wa_tlv(0x30, wa_uint($k[-1]) . wa_uint($k[-2]));
        $der = wa_tlv(0x30, wa_tlv(0x30, hex2bin('06092a864886f70d0101010500')) . wa_tlv(3, "\0" . $rsa));
    } else throw new RuntimeException('unsupported key');
    return "-----BEGIN PUBLIC KEY-----\n" . chunk_split(base64_encode($der), 64, "\n") . "-----END PUBLIC KEY-----\n";
}
function wa_clientData($json, $type, $challenge, $origins) {
    $c = json_decode($json, true);
    if (!is_array($c) || ($c['type'] ?? '') !== $type || !is_string($c['challenge'] ?? null)
        || !hash_equals($challenge, $c['challenge']) || !in_array($c['origin'] ?? '', $origins, true)
        || !empty($c['crossOrigin'])) throw new RuntimeException('client data');
}
function wa_authData($d, $rpId) {
    $i = 0;
    if (!hash_equals(hash('sha256', $rpId, true), wa_take($d, $i, 32))) throw new RuntimeException('rp id');
    $flags = ord(wa_take($d, $i, 1));
    if (($flags & 0x05) !== 0x05) throw new RuntimeException('user not verified');
    $r = ['count' => hexdec(bin2hex(wa_take($d, $i, 4)))];
    if ($flags & 0x40) {
        wa_take($d, $i, 16);
        $len = hexdec(bin2hex(wa_take($d, $i, 2)));
        if ($len < 1 || $len > 1023) throw new RuntimeException('credential id');
        $r['id'] = wa_take($d, $i, $len);
        $r['pem'] = wa_cosePem(wa_cbor($d, $i));
    }
    return $r;
}
