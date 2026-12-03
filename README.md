# PQC Workshop

What post-quantum cryptography (PQC) is, and how to apply it on Linux servers.

## What is PQC?

Post-quantum cryptography is cryptography designed to remain secure against both classical computers and cryptographically relevant quantum computers.

Today's widely used public-key algorithms — RSA, ECDSA, ECDH, and EdDSA — rely on integer factorization and discrete logarithms. A sufficiently powerful quantum computer running Shor's algorithm could break them. Symmetric cryptography (AES) and hash functions (SHA-256) are much less affected: Grover's algorithm only halves their effective security, which can be compensated for with larger keys and outputs.

PQC does **not** mean quantum cryptography. It runs on classical hardware and protects classical systems against future quantum attacks.

### Why it matters now: harvest now, decrypt later

An attacker can record encrypted traffic today and decrypt it years later, once a quantum computer is available. Data with a long secrecy lifetime — health records, state secrets, credentials, source code, and backups — is already at risk. That is why migration should start before quantum computers arrive, not after.

## The NIST standards

NIST standardized the first PQC algorithms in 2024:

| Standard | Algorithm | Use | Based on |
| --- | --- | --- | --- |
| FIPS 203 | ML-KEM (formerly Kyber) | Key encapsulation / key exchange | Module lattices |
| FIPS 204 | ML-DSA (formerly Dilithium) | Digital signatures | Module lattices |
| FIPS 205 | SLH-DSA (formerly SPHINCS+) | Digital signatures | Hash functions |

Other algorithms, such as the stateful hash-based signature scheme LMS/XMSS and the code-based KEM Classic McEliece, are standardized or in progress for specific use cases.

## Hybrid cryptography

During migration, the recommended approach is **hybrid**: combine a classical algorithm with a PQC algorithm, so the result is secure as long as at least one of them holds.

Examples:

- SSH: `sntrup761x25519-sha512` (Streamlined NTRU Prime + X25519)
- TLS: X25519 + ML-KEM-768
- VPNs: classical key exchange + ML-KEM

Hybrid modes protect against both a flaw in a new PQC algorithm and a future quantum break of the classical one.

## PQC on Linux servers

### 1. SSH

OpenSSH 9.0 and later support the hybrid key exchange `sntrup761x25519-sha512@openssh.com`, and it is the default in recent releases.

Check what your server supports:

```bash
ssh -Q kex | grep -i -E "sntrup|mlkem|kem"
```

Force a PQC hybrid key exchange for a connection:

```bash
ssh -o KexAlgorithms=sntrup761x25519-sha512@openssh.com user@server
```

On the server, in `/etc/ssh/sshd_config`, prefer hybrid key exchange algorithms and restart `sshd`:

```bash
sudo systemctl restart sshd
```

Note: SSH host and user keys (Ed25519, ECDSA, RSA) are signatures, not key exchange. PQC signatures for SSH authentication are still being standardized and deployed, so key exchange is the practical first step.

### 2. TLS and OpenSSL

OpenSSL 3.5 and later include ML-KEM, ML-DSA, and SLH-DSA. Check support:

```bash
openssl list -kem-algorithms | grep -i ml-kem
openssl list -signature-algorithms | grep -i ml-dsa
```

For older OpenSSL versions, the [Open Quantum Safe](https://openquantumsafe.org/) `oqs-provider` adds PQC algorithms to OpenSSL 3.x.

To offer a hybrid TLS key exchange, configure your TLS stack (for example, nginx, Apache, or HAProxy with OpenSSL 3.5+) to prefer an `X25519MLKEM768` group, and test it with a client that supports it.

### 3. VPNs and other services

- **WireGuard:** the protocol itself is not PQC yet, but pre-shared keys and hybrid key exchange are being added in implementations. Check your distribution's WireGuard version before relying on it.
- **IPsec (strongSwan):** supports ML-KEM through the OQS plugin in recent versions.
- **DNS, email, and certificates:** PQC support depends on the software stack. Larger keys and signatures affect certificate size, DNS response size, and handshake performance, so test before rolling out widely.

### 4. Inventory first

Before changing anything, inventory where public-key cryptography is used:

1. TLS certificates and their key types
2. SSH host keys and allowed key exchange algorithms
3. VPN endpoints
4. Code signing and package signing keys
5. Long-lived encrypted backups and data

Prioritize systems that protect long-lived secrets and externally reachable services.

## Workshop labs

- `labs/01-ssh-hybrid-kex/` — enable and verify hybrid key exchange in OpenSSH
- `labs/02-openssl-ml-kem/` — generate ML-KEM keys and test a hybrid TLS handshake
- `labs/03-inventory/` — inventory cryptography usage on a Linux server

## Roadmap

- [ ] SSH hybrid key exchange lab
- [ ] OpenSSL / TLS hybrid lab
- [ ] Inventory script
- [ ] Migration checklist for production servers

## References

- NIST PQC standardization: <https://csrc.nist.gov/projects/post-quantum-cryptography>
- FIPS 203 (ML-KEM), FIPS 204 (ML-DSA), FIPS 205 (SLH-DSA)
- Open Quantum Safe project: <https://openquantumsafe.org/>
- OpenSSH release notes: <https://www.openssh.com/releasenotes.html>
- OpenSSL 3.5 release notes: <https://www.openssl.org/blog/blog/2025/04/08/openssl-3.5/>

## License

To be decided.
