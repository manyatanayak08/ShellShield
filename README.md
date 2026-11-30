# ShellShield 🛡️
### Password Strength Analyzer with Breach-List Verification
**Course:** Linux & Shell Programming (CSET-213)  
**Platform:** Ubuntu Linux / Terminal  
**Tech Stack:** Bash, Python 3, SHA-1, Shannon Information Theory  

---

## 📌 Project Overview
**ShellShield** is a dual-engine terminal security utility designed to evaluate password strength using:
1. **Mathematical Randomness:** Shannon Entropy calculation in bits.
2. **Offline Breach Verification:** Instant SHA-1 hashing matched against the **Full RockYou breach dataset (14,344,392 authentic leaked passwords)** with fallback to SecLists 10K. Lookups use POSIX memory mapping (`mmap`) to finish scans in $< 0.4\text{ seconds}$.
3. **Hygiene Rules & Blacklists:** Character set diversity and custom banned keywords (e.g., `admin`, `cset213`, `student`).
4. **Offline Cracking Estimation:** Brute-force time projection against high-performance GPU rigs ($10^{10}$ guesses/sec).
5. **Interactive Terminal Suite:** Bash menu supporting single interactive checks, line-by-line batch file processing, and timestamped audit logs.

---

## 🏗️ Project Architecture & Directory Layout

```text
ShellShield/
├── checker.py                 # Core Python engine (math, entropy, SHA-1, mmap search)
├── server.py                  # Zero-dependency local HTTP server (http.server)
├── shellshield.sh             # Main interactive Bash menu & audit suite
├── setup.sh                   # Environment configuration & chmod permissions
├── web/
│   └── index.html             # Minimalist engineering frontend (no AI fluff)
├── data/
│   ├── rockyou.txt            # Full RockYou dataset (14,344,392 authentic leaked passwords)
│   ├── breach_list.txt        # SecLists top 10,001 common passwords
│   ├── banned_words.txt       # Custom forbidden keyword dictionary
│   └── sample_passwords.txt   # Test dataset for batch verification
├── logs/
│   └── reports.log            # Timestamped audit trail (date command)
├── .gitignore                 # Version control hygiene
└── README.md                  # Project documentation & viva guide
```

---

## 🔬 Theoretical Foundations

### 1. Shannon Entropy Formula
Shannon Entropy measures information density and unpredictability:

$$H = -\sum_{i=1}^{n} P(x_i) \cdot \log_2(P(x_i))$$

$$\text{Total Entropy (bits)} = H \times \text{Length}$$

* Where $P(x_i)$ is the probability (frequency) of character $x_i$ within the password.
* **Low Entropy ($< 35$ bits):** Predictable patterns (e.g. `aaaaaa`, `123456`).
* **Medium Entropy ($35 - 60$ bits):** Moderate variance.
* **High Entropy ($> 60$ bits):** High unpredictability and resistance to guessing.

### 2. Offline SHA-1 Breach Lookup
To check if a password was previously leaked without transmitting sensitive credentials over the internet:
1. ShellShield calculates the SHA-1 hash (40-character hex string) locally:
   $$\text{SHA-1}(\text{"dragon"}) = \text{AF8978B1797B72ACFFF9595A5A2A373EC3D9106D}$$
2. The hash is compared against the local database in memory. Lookups take $< 1\text{ ms}$ with complete offline privacy.

---

## ⚙️ Installation & Setup (Ubuntu Linux)

```bash
# 1. Clone repository
git clone <your-repo-url>
cd ShellShield

# 2. Make setup script executable and run it
chmod +x setup.sh
./setup.sh
```

`setup.sh` will:
* Check for Python 3 availability.
* Create required directories (`data/`, `logs/`).
* Download the official 10,000 real breach wordlist if missing.
* Set Linux file permissions:
  * Scripts: `chmod 755` (Read, Write, Execute for owner; Read & Execute for others)
  * Data: `chmod 644` (Read & Write for owner; Read only for others)

---

## 🚀 How to Run

### 1. Interactive Suite (Recommended)
Launch the main Bash terminal menu:
```bash
./shellshield.sh
```

Menu Options:
* **Option 1: Single Password Check** (supports visible or masked `read -s` input).
* **Option 2: Batch Analysis** (reads a file line-by-line using a Bash loop and displays a formatted summary table).
* **Option 3: View Audit Logs** (uses Linux `tail -n 20` to view timestamped activity).
* **Option 4: Clear Logs** (truncates `reports.log` with user confirmation).
* **Option 5: Exit**.

### 2. Direct CLI (Python Engine)
You can also run the engine directly:
```bash
# Check single password
python3 checker.py -p "K9#mQ!9vLz$2@Wp" -b data/breach_list.txt -w data/banned_words.txt

# JSON output mode (used by Bash scripts)
python3 checker.py -p "Password123!" --json
```

---

## 📝 Timestamped Audit Logging
ShellShield maintains an audit trail in `logs/reports.log` formatted via the Linux `date` command:
```text
[2026-11-30 08:45:10] [SESSION] ShellShield interactive session started
[2026-11-30 08:45:23] [SINGLE_CHECK] Password analyzed (Length: 6, SHA1: AF8978B1797B72ACFFF9595A5A2A373EC3D9106D)
[2026-11-30 08:46:12] [BATCH_CHECK] File: data/sample_passwords.txt | Total: 10 | Weak: 5 | Medium: 2 | Strong: 3
[2026-11-30 08:46:50] [SESSION] ShellShield session ended normally
```

---

## 🎓 Linux & Shell Viva / Presentation Q&A

**Q1: Why did you split the project between Bash and Python?**  
> *Answer:* Bash is ideal for orchestrating operating system workflows (terminal menus, managing file permissions with `chmod`, batch reading with loops, timestamping with `date`, and directory handling). Python is chosen for heavy math (logarithms for Shannon Entropy) and cryptographic hashing (`hashlib.sha1`).

**Q2: What is the purpose of `chmod 755` vs `chmod 644`?**  
> *Answer:* `755` (`rwxr-xr-x`) allows scripts like `setup.sh` and `shellshield.sh` to be executed as programs by users while keeping write access restricted to the owner. `644` (`rw-r--r--`) ensures data files like `breach_list.txt` can be read by any process but cannot be executed as binaries.

**Q3: How does batch checking work in Bash?**  
> *Answer:* It uses the canonical Bash pattern `while IFS= read -r line; do ... done < "$file"`. `IFS=` prevents leading/trailing whitespace stripping, and `-r` prevents backslash interpretation, ensuring robust line-by-line reading.

**Q4: How does offline breach verification preserve privacy?**  
> *Answer:* Because no passwords or hashes are sent to third-party APIs over the network. Both SHA-1 calculation and breach-list comparisons occur strictly within local RAM and storage.
