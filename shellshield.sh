#!/bin/bash
# ==============================================================================
# ShellShield - Main Interactive Terminal Suite
# Course: Linux & Shell Programming (CSET-213)
# 
# Key Shell Concepts Demonstrated:
#   - Shebang & environment detection (python3 vs python)
#   - Terminal UI with ANSI color styling
#   - Modular Bash functions with local variables
#   - User input handling (masked `read -s` vs visible `read`)
#   - File iteration with `while IFS= read -r` loop
#   - Timestamped logging using the Linux `date` command
#   - Menu loop controlled by `while true` and `case` switch statements
# ==============================================================================

# Ensure logs directory exists
mkdir -p logs

# Configuration paths
DATA_DIR="data"
if [ -f "$DATA_DIR/rockyou.txt" ] && [ -s "$DATA_DIR/rockyou.txt" ]; then
    BREACH_FILE="$DATA_DIR/rockyou.txt"
    BREACH_DB_NAME="RockYou.txt (14.3+ Million Leaked Passwords)"
else
    BREACH_FILE="$DATA_DIR/breach_list.txt"
    BREACH_DB_NAME="SecLists Top 10,000 Common Credentials"
fi

BREACH_ARGS=(-b "$BREACH_FILE")
if [ -f "$DATA_DIR/sha1_breach_list.txt" ] && [ -s "$DATA_DIR/sha1_breach_list.txt" ]; then
    BREACH_ARGS+=("$DATA_DIR/sha1_breach_list.txt")
    BREACH_DB_NAME="$BREACH_DB_NAME + SHA-1 Hash DB"
fi

BANNED_FILE="$DATA_DIR/banned_words.txt"
LOG_FILE="logs/reports.log"

# Detect Python interpreter (python3 on Ubuntu, python fallback)
if command -v python3 >/dev/null 2>&1; then
    PY_CMD="python3"
elif command -v python >/dev/null 2>&1; then
    PY_CMD="python"
else
    echo "Error: Python is not installed. Please run ./setup.sh first."
    exit 1
fi

# ANSI Colors for terminal output
C_RESET="\033[0m"
C_BOLD="\033[1m"
C_RED="\033[91m"
C_GREEN="\033[92m"
C_YELLOW="\033[93m"
C_BLUE="\033[94m"
C_CYAN="\033[96m"

# ------------------------------------------------------------------------------
# Function: log_event
# Appends a timestamped entry to logs/reports.log using the `date` command
# ------------------------------------------------------------------------------
log_event() {
    local category="$1"
    local message="$2"
    # Format: YYYY-MM-DD HH:MM:SS
    local current_time
    current_time=$(date '+%Y-%m-%d %H:%M:%S')

    # Append to log file using >> redirection
    echo "[$current_time] [$category] $message" >> "$LOG_FILE"
}

# ------------------------------------------------------------------------------
# Function: print_banner
# Displays ASCII header for the project
# ------------------------------------------------------------------------------
print_banner() {
    echo -e "${C_CYAN}${C_BOLD}"
    echo "=========================================================="
    echo "   ____  _          _ _ ____  _     _      _     _ "
    echo "  / ___|| |__   ___| | / ___|| |__ (_) ___| | __| |"
    echo "  \___ \| '_ \ / _ \ | \___ \| '_ \| |/ _ \ |/ _\` |"
    echo "   ___) | | | |  __/ | |___) | | | | |  __/ | (_| |"
    echo "  |____/|_| |_|\___|_|_|____/|_| |_|_|\___|_|\__,_|"
    echo "   Password Strength Analyzer & Breach Verification       "
    echo "   CSET-213: Linux & Shell Programming Mini Project       "
    echo "=========================================================="
    echo -e "${C_GREEN}[*] Active Breach DB: $BREACH_DB_NAME${C_RESET}"
    echo "=========================================================="
}

# ------------------------------------------------------------------------------
# Function: single_check
# Handles analysis for a single user-input password
# ------------------------------------------------------------------------------
single_check() {
    echo ""
    echo -e "${C_BOLD}--- [1] Single Password Security Check ---${C_RESET}"
    echo "Choose password input mode:"
    echo "  1) Visible (characters show on screen)"
    echo "  2) Hidden/Masked (characters hidden for privacy)"
    read -rp "Select mode [1/2, default 1]: " mode_choice

    local password=""
    if [ "$mode_choice" = "2" ]; then
        echo -n "Enter password (input will be hidden): "
        # `read -s` prevents terminal echo (secure input)
        read -rs password
        echo ""
    else
        read -rp "Enter password to analyze: " password
    fi

    # Validation: empty password
    if [ -z "$password" ]; then
        echo -e "${C_RED}[!] Error: Password cannot be empty.${C_RESET}"
        return
    fi

    echo ""
    # Execute Python core engine
    $PY_CMD checker.py -p "$password" "${BREACH_ARGS[@]}" -w "$BANNED_FILE"

    # Log the event with timestamp
    # Note: For privacy in logs, we record length and SHA-1 hash instead of plain password
    local sha1_hash
    sha1_hash=$($PY_CMD -c "import hashlib; print(hashlib.sha1('$password'.encode()).hexdigest().upper())")
    log_event "SINGLE_CHECK" "Password analyzed (Length: ${#password}, SHA1: $sha1_hash)"

    echo ""
    echo -e "${C_GREEN}[✓] Log entry recorded in $LOG_FILE${C_RESET}"
}

# ------------------------------------------------------------------------------
# Function: batch_check
# Analyzes passwords from an external file line-by-line using a Bash loop
# ------------------------------------------------------------------------------
batch_check() {
    echo ""
    echo -e "${C_BOLD}--- [2] Batch Password File Analysis ---${C_RESET}"
    echo "Default test file: data/sample_passwords.txt"
    read -rp "Enter path to file [Press Enter for default]: " file_path

    # Use default if user pressed Enter
    if [ -z "$file_path" ]; then
        file_path="data/sample_passwords.txt"
    fi

    # Check if the file exists and is readable
    if [ ! -r "$file_path" ]; then
        echo -e "${C_RED}[!] Error: File '$file_path' not found or not readable.${C_RESET}"
        return
    fi

    local total_count
    total_count=$(grep -c . "$file_path" 2>/dev/null || wc -l < "$file_path")
    echo -e "[*] Loaded file with ${C_CYAN}${total_count}${C_RESET} passwords."
    echo "Starting batch analysis..."
    echo "----------------------------------------------------------"
    printf "%-4s | %-20s | %-10s | %-15s | %-8s\n" "#" "Password" "Entropy" "Crack Time" "Rating"
    echo "----------------------------------------------------------"

    local idx=0
    local weak_count=0
    local med_count=0
    local strong_count=0

    # Bash `while IFS= read -r` loop reads file line by line safely
    while IFS= read -r line || [ -n "$line" ]; do
        # Trim leading/trailing whitespace
        local pwd
        pwd=$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

        # Skip empty lines or comments
        [ -z "$pwd" ] && continue
        [[ "$pwd" =~ ^# ]] && continue

        idx=$((idx + 1))

        # Call python to parse JSON output for bash processing
        local json_data
        json_data=$($PY_CMD checker.py -p "$pwd" "${BREACH_ARGS[@]}" -w "$BANNED_FILE" --json 2>/dev/null)

        local entropy
        local crack_time
        local rating
        local is_breached

        # Extract values using simple python helper (no jq required)
        entropy=$($PY_CMD -c "import json; d=json.loads('''$json_data'''); print(d.get('entropy_bits', 0))")
        crack_time=$($PY_CMD -c "import json; d=json.loads('''$json_data'''); print(d.get('crack_time_estimate', 'N/A'))")
        rating=$($PY_CMD -c "import json; d=json.loads('''$json_data'''); print(d.get('rating', 'UNKNOWN'))")
        is_breached=$($PY_CMD -c "import json; d=json.loads('''$json_data'''); print(d.get('is_breached', False))")

        # Color rating and update counters
        local colored_rating=""
        if [[ "$rating" =~ ^WEAK ]]; then
            colored_rating="${C_RED}WEAK${C_RESET}"
            weak_count=$((weak_count + 1))
        elif [[ "$rating" =~ ^STRONG ]]; then
            colored_rating="${C_GREEN}STRONG${C_RESET}"
            strong_count=$((strong_count + 1))
        else
            colored_rating="${C_YELLOW}MEDIUM${C_RESET}"
            med_count=$((med_count + 1))
        fi

        # Truncate password for clean terminal table display
        local display_pwd="$pwd"
        if [ ${#display_pwd} -gt 18 ]; then
            display_pwd="${display_pwd:0:15}..."
        fi

        printf "%-4d | %-20s | %-10s | %-15s | %b\n" "$idx" "$display_pwd" "$entropy" "${crack_time:0:15}" "$colored_rating"

    done < "$file_path"

    echo "----------------------------------------------------------"
    echo -e "${C_BOLD}Batch Analysis Summary:${C_RESET}"
    echo -e "  Total Analyzed: $idx"
    echo -e "  ${C_RED}Weak${C_RESET}         : $weak_count"
    echo -e "  ${C_YELLOW}Medium${C_RESET}       : $med_count"
    echo -e "  ${C_GREEN}Strong${C_RESET}       : $strong_count"

    # Timestamped logging of batch result
    log_event "BATCH_CHECK" "File: $file_path | Total: $idx | Weak: $weak_count | Medium: $med_count | Strong: $strong_count"
    echo -e "${C_GREEN}[✓] Batch summary logged to $LOG_FILE${C_RESET}"
}

# ------------------------------------------------------------------------------
# Function: view_logs
# Displays the last 20 entries in logs/reports.log using the `tail` command
# ------------------------------------------------------------------------------
view_logs() {
    echo ""
    echo -e "${C_BOLD}--- [3] Timestamped Audit Logs (Last 20 Entries) ---${C_RESET}"
    if [ ! -f "$LOG_FILE" ] || [ ! -s "$LOG_FILE" ]; then
        echo -e "${C_YELLOW}[!] No logs found yet. Run an analysis first!${C_RESET}"
        return
    fi

    echo -e "${C_CYAN}Displaying recent entries from $LOG_FILE:${C_RESET}"
    echo "----------------------------------------------------------"
    # Linux `tail -n 20` displays the last 20 lines of the file
    tail -n 20 "$LOG_FILE"
    echo "----------------------------------------------------------"
    local total_logs
    total_logs=$(wc -l < "$LOG_FILE")
    echo "Total entries in log file: $total_logs"
}

# ------------------------------------------------------------------------------
# Function: clear_logs
# Clears the log file after user confirmation
# ------------------------------------------------------------------------------
clear_logs() {
    echo ""
    echo -e "${C_BOLD}--- [4] Clear Audit Logs ---${C_RESET}"
    read -rp "Are you sure you want to clear $LOG_FILE? (y/N): " confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        # `> file` truncates file to 0 bytes
        > "$LOG_FILE"
        log_event "SYSTEM" "Audit logs cleared by user"
        echo -e "${C_GREEN}[✓] Logs cleared successfully.${C_RESET}"
    else
        echo "Operation cancelled."
    fi
}

# ------------------------------------------------------------------------------
# Function: launch_web_ui
# Launches the minimal engineering web interface at http://localhost:5000
# ------------------------------------------------------------------------------
launch_web_ui() {
    echo ""
    echo -e "${C_BOLD}--- [5] Launching Minimal Web Frontend ---${C_RESET}"
    echo -e "Starting ShellShield web server on ${C_CYAN}http://localhost:5000${C_RESET}..."
    echo -e "${C_YELLOW}Press Ctrl+C in this terminal when you want to stop the web server.${C_RESET}"
    echo ""
    log_event "SYSTEM" "Web interface started on port 5000"
    $PY_CMD server.py
}

# ------------------------------------------------------------------------------
# Main Application Loop
# Demonstrates Bash `while true` loop and `case` switch statement
# ------------------------------------------------------------------------------
main() {
    # Log session start
    log_event "SESSION" "ShellShield interactive session started"

    while true; do
        print_banner
        echo "Main Menu:"
        echo "  1) Single Password Check (Interactive & Deep Analysis)"
        echo "  2) Batch Password Check (Process File Line-by-Line)"
        echo "  3) View Timestamped Audit Logs (tail -n 20)"
        echo "  4) Clear Audit Logs"
        echo "  5) Launch Minimal Web Interface (http://localhost:5000)"
        echo "  6) Exit"
        echo ""
        read -rp "Please enter your choice [1-6]: " choice

        case "$choice" in
            1)
                single_check
                ;;
            2)
                batch_check
                ;;
            3)
                view_logs
                ;;
            4)
                clear_logs
                ;;
            5)
                launch_web_ui
                ;;
            6)
                echo ""
                echo -e "${C_GREEN}Thank you for using ShellShield! Exiting.${C_RESET}"
                log_event "SESSION" "ShellShield session ended normally"
                exit 0
                ;;
            *)
                echo -e "${C_RED}[!] Invalid option '$choice'. Please choose 1, 2, 3, 4, 5, or 6.${C_RESET}"
                ;;
        esac

        echo ""
        read -rp "Press [Enter] to return to the menu..." dummy
        # In Linux, `clear` cleans the screen for a fresh menu display
        clear 2>/dev/null || echo ""
    done
}

# Invoke entry point
main
