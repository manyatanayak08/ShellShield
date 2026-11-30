#!/bin/bash
# ==============================================================================
# ShellShield - Setup and Initialization Script
# Course: Linux & Shell Programming (CSET-213)
# Description:
#   1. Verifies Python 3 and essential utilities (curl/wget).
#   2. Creates required project directories (data/, logs/).
#   3. Downloads the official 10,000 SecLists breached passwords list.
#   4. Initializes custom banned-words dictionary and sample batch test list.
#   5. Configures correct Linux file permissions (chmod).
# ==============================================================================

# ANSI Color Codes for clean Linux terminal styling
C_RESET="\033[0m"
C_BOLD="\033[1m"
C_GREEN="\033[32m"
C_YELLOW="\033[33m"
C_CYAN="\033[36m"
C_RED="\033[31m"

echo -e "${C_CYAN}${C_BOLD}"
echo "=========================================================="
echo "          ShellShield Environment Setup                   "
echo "=========================================================="
echo -e "${C_RESET}"

# ------------------------------------------------------------------------------
# 1. Check for Python 3
# ------------------------------------------------------------------------------
echo -n "[*] Checking for Python 3... "
if command -v python3 >/dev/null 2>&1; then
    PY_VERSION=$(python3 --version 2>&1)
    echo -e "${C_GREEN}[FOUND] ($PY_VERSION)${C_RESET}"
elif command -v python >/dev/null 2>&1; then
    PY_VERSION=$(python --version 2>&1)
    echo -e "${C_GREEN}[FOUND] ($PY_VERSION)${C_RESET}"
else
    echo -e "${C_RED}[MISSING]${C_RESET}"
    echo -e "${C_RED}Error: Python 3 is not installed.${C_RESET}"
    echo "Please install it using: sudo apt update && sudo apt install python3"
    exit 1
fi

# ------------------------------------------------------------------------------
# 2. Create Project Directory Structure
# ------------------------------------------------------------------------------
echo -n "[*] Creating required directories (data/, logs/)... "
mkdir -p data logs
echo -e "${C_GREEN}[OK]${C_RESET}"

# ------------------------------------------------------------------------------
# 3. Setup Breach Wordlist (RockYou 14M or SecLists 10K)
# ------------------------------------------------------------------------------
ROCKYOU_FILE="data/rockyou.txt"
BREACH_FILE="data/breach_list.txt"
WORDLIST_URL="https://raw.githubusercontent.com/danielmiessler/SecLists/master/Passwords/Common-Credentials/10k-most-common.txt"

if [ -f "$ROCKYOU_FILE" ] && [ -s "$ROCKYOU_FILE" ]; then
    echo -e "[*] Full RockYou Database detected: ${C_GREEN}14,344,392 authentic leaked passwords${C_RESET} [ACTIVE]."
elif [ -f "$BREACH_FILE" ] && [ -s "$BREACH_FILE" ]; then
    LINE_COUNT=$(wc -l < "$BREACH_FILE" 2>/dev/null || echo "10,001")
    echo -e "[*] Breach wordlist exists with ${C_GREEN}${LINE_COUNT} passwords${C_RESET}."
else
    echo -e "[*] Downloading 10,000 most common breached passwords from SecLists..."
    if command -v curl >/dev/null 2>&1; then
        curl -s -L "$WORDLIST_URL" -o "$BREACH_FILE"
    elif command -v wget >/dev/null 2>&1; then
        wget -q "$WORDLIST_URL" -O "$BREACH_FILE"
    else
        # Fallback using Python's built-in urllib if neither curl nor wget is found
        python3 -c "
import urllib.request
req = urllib.request.Request('$WORDLIST_URL', headers={'User-Agent': 'ShellShieldSetup'})
with urllib.request.urlopen(req) as resp, open('$BREACH_FILE', 'wb') as f:
    f.write(resp.read())
"
    fi

    if [ -f "$BREACH_FILE" ] && [ -s "$BREACH_FILE" ]; then
        LINE_COUNT=$(wc -l < "$BREACH_FILE")
        echo -e "${C_GREEN}[SUCCESS] Downloaded ${LINE_COUNT} breached passwords.${C_RESET}"
    else
        echo -e "${C_YELLOW}[WARNING] Could not download wordlist online. Creating local starter list...${C_RESET}"
        cat << 'EOF' > "$BREACH_FILE"
123456
password
123456789
12345678
12345
111111
1234567
sunshine
qwerty
iloveyou
princess
admin
welcome
monkey
dragon
EOF
        echo -e "${C_GREEN}[OK] Starter breach list created with 15 common passwords.${C_RESET}"
    fi
fi

# ------------------------------------------------------------------------------
# 4. Create Banned-Words List (if not present)
# ------------------------------------------------------------------------------
BANNED_FILE="data/banned_words.txt"
if [ ! -f "$BANNED_FILE" ]; then
    echo -n "[*] Creating default banned-words dictionary... "
    cat << 'EOF' > "$BANNED_FILE"
# Custom Banned Words List
# Passwords containing these terms will be flagged
admin
administrator
password
passcode
secret
welcome
root
login
guest
qwerty
cset213
student
university
college
india
delhi
default
master
system
user
changeme
123456
test
demo
EOF
    echo -e "${C_GREEN}[OK]${C_RESET}"
fi

# ------------------------------------------------------------------------------
# 5. Create Sample Passwords File (for Batch Checking)
# ------------------------------------------------------------------------------
SAMPLE_FILE="data/sample_passwords.txt"
if [ ! -f "$SAMPLE_FILE" ]; then
    echo -n "[*] Creating sample file for batch testing ($SAMPLE_FILE)... "
    cat << 'EOF' > "$SAMPLE_FILE"
123456
dragon
qwerty
pass123
Admin@2024!
cset213Secure
K9#mQ!9vLz$2@Wp
correcthorsebatterystaple
my_dog_name_is_rocky
S#3ll$hi3ld_Pr0j3ct!
EOF
    echo -e "${C_GREEN}[OK]${C_RESET}"
fi

# ------------------------------------------------------------------------------
# 6. Apply Linux File Permissions (chmod)
# ------------------------------------------------------------------------------
echo -n "[*] Setting file permissions (chmod)... "
# 755 (rwxr-xr-x) for scripts so owner can read/write/execute, others can execute
chmod 755 setup.sh 2>/dev/null || true
[ -f "shellshield.sh" ] && chmod 755 shellshield.sh 2>/dev/null || true
chmod 755 checker.py 2>/dev/null || true
[ -f "server.py" ] && chmod 755 server.py 2>/dev/null || true

# 644 (rw-r--r--) for data files (read-only for non-owners)
chmod 644 data/* 2>/dev/null || true

# 755 for directories
chmod 755 data logs 2>/dev/null || true
echo -e "${C_GREEN}[OK] (Scripts set to 755, Data files set to 644)${C_RESET}"

# ------------------------------------------------------------------------------
# 7. Summary
# ------------------------------------------------------------------------------
echo ""
echo -e "${C_GREEN}${C_BOLD}✓ ShellShield setup is complete!${C_RESET}"
echo -e "You can now test passwords using: ${C_CYAN}python3 checker.py -p \"yourpassword\" -b data/breach_list.txt -w data/banned_words.txt${C_RESET}"
echo "=========================================================="
