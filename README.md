# PQC Workshop

Learn what post-quantum cryptography (PQC) protects, then verify hybrid SSH and TLS on Linux. The [slide deck](https://brun3y.github.io/pqc-workshop/) follows the visual style of [*Cybersecurity in the Quantum Era*](https://brun3y.github.io/quantum-and-cybersecurity/#1). This independent workshop runs on classical hardware and does not use Qiskit or require a quantum computer.

| Track | What you can run |
| --- | --- |
| [Ubuntu Server](#ubuntu-server-track) | Hybrid OpenSSH, standalone ML-KEM, hybrid TLS 1.3 and read-only inventory |
| [Open in Google Colab](https://colab.research.google.com/github/BrUn3y/pqc-workshop/blob/main/notebooks/pqc-workshop.ipynb) | Standalone ML-KEM, hybrid TLS on loopback and read-only inventory; no SSH server |

## What PQC protects

- A sufficiently powerful, fault-tolerant quantum computer running Shor’s algorithm could break RSA and elliptic-curve public-key schemes such as ECDH, ECDSA and EdDSA. Grover’s algorithm gives a quadratic speedup for idealized brute-force search; it does not break symmetric encryption and hashes the way Shor breaks RSA and ECC. The practical impact and security margin depend on parameters and the attack model.
- **Harvest now, decrypt later:** someone can record encrypted traffic today and try to recover session keys in the future. Prioritize data that must remain confidential for years. Key exchange protects session confidentiality; signatures authenticate peers or data. Plan both migrations, even if you start with key exchange.
- A properly designed hybrid key exchange combines classical and post-quantum secrets to preserve key-establishment security if one component fails under the protocol’s assumptions. The resulting connection can still authenticate with classical signatures, as both workshop demos do.

| NIST standard (2024) | Algorithm | Purpose |
| --- | --- | --- |
| [FIPS 203](https://csrc.nist.gov/pubs/fips/203/final) | ML-KEM, derived from Kyber | Key encapsulation: establish a shared secret |
| [FIPS 204](https://csrc.nist.gov/pubs/fips/204/final) | ML-DSA, derived from Dilithium | Digital signatures |
| [FIPS 205](https://csrc.nist.gov/pubs/fips/205/final) | SLH-DSA, derived from SPHINCS+ | Stateless hash-based digital signatures |

## Ubuntu Server track

Use a disposable [Ubuntu Server 26.04 LTS](https://ubuntu.com/download/server) VM or an Ubuntu 26.04 lab machine with `sudo`. Run these commands in its terminal; no new inbound firewall rules, public IP or port forwarding are required. Do not run the exercises on a production host. The labs do not edit `/etc/ssh`, restart the system SSH service or change the system trust store.

```bash
sudo apt update
sudo apt install -y git openssh-client openssh-server openssl
git clone https://github.com/BrUn3y/pqc-workshop.git
cd pqc-workshop

bash labs/01-ssh-hybrid-kex/run.sh
bash labs/02-openssl-ml-kem/run.sh
bash labs/03-inventory/run.sh
```

1. **SSH:** starts a separate, temporary `sshd` at `127.0.0.1:22222` with fresh Ed25519 keys; if the port is busy, run with `SSH_PORT=22223`. OpenSSH 9.0 made a `sntrup761` + X25519 hybrid the default at the time; 9.9 added `mlkem768x25519-sha256`, which became the default in 10.0. `ssh -Q kex` lists algorithms supported by the **client**. Look for `kex: algorithm: mlkem768x25519-sha256` in the actual connection, separately from `kex: host key algorithm: ssh-ed25519`.
2. **OpenSSL:** OpenSSL 3.5+ includes ML-KEM, ML-DSA and SLH-DSA. The standalone KEM exercise verifies that encapsulation and decapsulation produce the same 32-byte secret without printing it. The loopback TLS 1.3 exercise checks certificate verification and `Negotiated TLS1.3 group: X25519MLKEM768`; its temporary Ed25519 certificate is trusted only by the demo client. Pass `kem` or `tls` to run just one half.
3. **Inventory:** the script lists local CLI capabilities, not the effective policy or negotiated algorithms of deployed services. On an authorized server, check `sudo sshd -T` for effective SSH settings (use `-C` if `Match` rules apply). Record each TLS terminator and certificate key type, then verify groups with representative clients. Review VPN/IKE proposals, signing keys and backups separately.

## Google Colab track

Open the [notebook](https://colab.research.google.com/github/BrUn3y/pqc-workshop/blob/main/notebooks/pqc-workshop.ipynb) and run the cells top to bottom on a **CPU runtime**. It uses the same KEM, TLS and inventory scripts as the Ubuntu track. If system OpenSSL lacks the required features, the notebook builds a pinned, checksum-verified OpenSSL release in a temporary directory. It neither replaces system OpenSSL nor exposes a port outside the runtime. Colab is an ephemeral notebook environment, not a persistent Ubuntu Server or an SSH host; use the Ubuntu track for that.

To keep your own editable notebook, sign in to Google and choose **File → Save a copy in Drive**. Your copy does not change the original in the workshop repository. The presentation has a notebook QR code on the lab-environment slide and both the notebook and presentation QR codes on the final slide.

## Migration checklist

- Inventory first. Prioritize externally reachable services and workloads with long confidentiality requirements.
- Test hybrid key exchange in staging. Verify what clients actually negotiate and measure compatibility, handshake size and latency before rollout.
- Track signature and certificate migration separately. Do not assume the OpenSSL CLI reflects the library or provider linked by nginx, Apache, HAProxy or a VPN.

## References

- [NIST PQC project](https://csrc.nist.gov/projects/post-quantum-cryptography) and [PQC FAQs](https://csrc.nist.gov/projects/post-quantum-cryptography/faqs)
- [OpenSSH post-quantum guidance](https://www.openssh.org/pq.html) and [release notes](https://www.openssh.org/releasenotes.html)
- [OpenSSL 3.5 key encapsulation CLI](https://docs.openssl.org/3.5/man1/openssl-pkeyutl/) and [TLS group configuration](https://docs.openssl.org/3.5/man3/SSL_CTX_set1_curves/)
- [Google Colab FAQ](https://research.google.com/colaboratory/faq.html)
