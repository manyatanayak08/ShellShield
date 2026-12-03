"""
ShellShield - Password Strength Analyzer with Breach-List Verification
Component: checker.py (Core Python Engine)

This script analyzes a password for:
1. Shannon Entropy (randomness / information content)
2. Character rule validation (length, uppercase, lowercase, numbers, symbols)
3. SHA-1 hash generation and local breach-list lookup
4. Estimated time to crack (brute-force estimation)
"""

import sys
import math
import mmap
import hashlib
import argparse
from typing import Dict, Tuple, List


# ANSI Color Codes for terminal output
COLOR_RED = "\033[91m"
COLOR_YELLOW = "\033[93m"
COLOR_GREEN = "\033[92m"
COLOR_CYAN = "\033[96m"
COLOR_BOLD = "\033[1m"
COLOR_RESET = "\033[0m"


def calculate_shannon_entropy(password: str) -> float:
    """
    Calculates Shannon Entropy (H) in bits per character:
    H = - sum( p(x) * log2(p(x)) )
    Total Entropy (bits) = H * length of password.
    
    Why Shannon Entropy?
    It measures how unpredictable the sequence of characters is.
    Repeating 'aaaa' has zero entropy, while diverse characters have high entropy.
    """
    if not password:
        return 0.0

    length = len(password)
    # Count frequency of each unique character
    char_counts = {}
    for char in password:
        char_counts[char] = char_counts.get(char, 0) + 1

    # Calculate entropy using Shannon's formula
    entropy = 0.0
    for count in char_counts.values():
        probability = count / length
        entropy -= probability * math.log2(probability)

    # Total bits of entropy = entropy per character * total characters
    total_entropy_bits = entropy * length
    return round(total_entropy_bits, 2)


def check_character_rules(password: str) -> Dict[str, bool]:
    """
    Checks standard password hygiene rules:
    - Minimum length (at least 8 chars, ideally 12+)
    - Uppercase letters (A-Z)
    - Lowercase letters (a-z)
    - Digits (0-9)
    - Special symbols (!@#$%^&*...)
    """
    return {
        "length_ok": len(password) >= 8,
        "length_recommended": len(password) >= 12,
        "has_upper": any(c.isupper() for c in password),
        "has_lower": any(c.islower() for c in password),
        "has_digit": any(c.isdigit() for c in password),
        "has_symbol": any(not c.isalnum() for c in password)
    }


def estimate_time_to_crack(password: str) -> str:
    """
    Estimates brute-force time against an offline attacker guessing 
    at 10 billion (10^10) guesses/sec (modern GPU rig).
    
    Formula: Total Combinations = (Pool Size) ^ (Length)
    Time (seconds) = Total Combinations / Guesses Per Second
    """
    pool_size = 0
    if any(c.islower() for c in password):
        pool_size += 26
    if any(c.isupper() for c in password):
        pool_size += 26
    if any(c.isdigit() for c in password):
        pool_size += 10
    if any(not c.isalnum() for c in password):
        pool_size += 33  # standard printable symbols

    if pool_size == 0 or len(password) == 0:
        return "Instant"

    combinations = pool_size ** len(password)
    guesses_per_sec = 10_000_000_000  # 10 billion/sec

    seconds = combinations / guesses_per_sec

    if seconds < 1:
        return "Instantly (< 1 second)"
    elif seconds < 60:
        return f"{int(seconds)} seconds"
    elif seconds < 3600:
        return f"{int(seconds // 60)} minutes"
    elif seconds < 86400:
        return f"{int(seconds // 3600)} hours"
    elif seconds < 31536000:
        return f"{int(seconds // 86400)} days"
    elif seconds < 31536000 * 100:
        return f"{int(seconds // 31536000)} years"
    elif seconds < 31536000 * 1_000_000:
        return f"{int(seconds // (31536000 * 1000))} thousand years"
    else:
        return "Millions of years (Practically Uncrackable)"


def _search_single_breach_file(password: str, sha1_hash: str, breach_file_path: str) -> bool:
    """
    Searches a single breach file (plaintext or SHA-1 hashes) using mmap for fast lookup.
    Handles both LF (\\n) and CRLF (\\r\\n) line endings.
    """
    try:
        plain_bytes = password.encode("utf-8", errors="ignore")
        hash_bytes = sha1_hash.encode("ascii")

        with open(breach_file_path, "rb") as file:
            # Check for empty file
            file.seek(0, 2)
            file_size = file.tell()
            if file_size == 0:
                return False
            file.seek(0)

            with mmap.mmap(file.fileno(), 0, access=mmap.ACCESS_READ) as s:
                for token in (plain_bytes, hash_bytes):
                    # Middle of file (LF or CRLF)
                    if s.find(b"\n" + token + b"\n") != -1 or s.find(b"\n" + token + b"\r\n") != -1:
                        return True
                    # First line (followed by LF, CRLF, or EOF)
                    if (
                        s[:len(token) + 1] == token + b"\n"
                        or s[:len(token) + 2] == token + b"\r\n"
                        or (file_size == len(token) and s[:len(token)] == token)
                    ):
                        return True
                    # Last line without trailing newline
                    if file_size > len(token) and s[-(len(token) + 1):] == b"\n" + token:
                        return True
    except (FileNotFoundError, OSError, ValueError):
        # Fallback to standard streaming line iteration if mmap fails
        try:
            with open(breach_file_path, "r", encoding="latin-1", errors="ignore") as file:
                for line in file:
                    cleaned_line = line.strip()
                    if cleaned_line == password or cleaned_line.upper() == sha1_hash:
                        return True
        except FileNotFoundError:
            return False

    return False


def check_breach(password: str, breach_file_path=None) -> Tuple[bool, str]:
    """
    Calculates SHA-1 hash of the password and checks if it exists in one or more local breach wordlists.
    Supports both plaintext lists (e.g., rockyou.txt) and SHA-1 hash lists (e.g., sha1_breach_list.txt).
    """
    sha1_hash = hashlib.sha1(password.encode("utf-8")).hexdigest().upper()

    if not breach_file_path:
        return False, sha1_hash

    paths = [breach_file_path] if isinstance(breach_file_path, str) else list(breach_file_path)
    for path in paths:
        if path and _search_single_breach_file(password, sha1_hash, path):
            return True, sha1_hash

    return False, sha1_hash


def check_banned_words(password: str, banned_file_path: str = None) -> List[str]:
    """
    Checks if the password contains any dictionary-banned words (e.g., 'admin', 'cset213').
    Performs case-insensitive substring search.
    """
    if not banned_file_path:
        return []

    matched = []
    try:
        with open(banned_file_path, "r", encoding="utf-8", errors="ignore") as file:
            for line in file:
                word = line.strip()
                if not word or word.startswith("#"):
                    continue
                if word.lower() in password.lower():
                    matched.append(word)
    except FileNotFoundError:
        return []

    return matched


def evaluate_strength(rules: Dict[str, bool], entropy: float, is_breached: bool, banned_matches: List[str] = None) -> Tuple[str, str]:
    """
    Determines overall strength category: WEAK, MEDIUM, STRONG.
    Returns (Rating, Color Code).
    """
    # If found in a breach database, immediately flag as WEAK
    if is_breached:
        return "WEAK (COMPROMISED IN BREACH)", COLOR_RED

    # If contains banned words, immediately flag as WEAK
    if banned_matches:
        words = ", ".join(banned_matches[:3])
        return f"WEAK (CONTAINS BANNED WORD: {words})", COLOR_RED

    rule_score = sum([
        rules["length_ok"],
        rules["length_recommended"],
        rules["has_upper"],
        rules["has_lower"],
        rules["has_digit"],
        rules["has_symbol"]
    ])

    # Weak criteria: less than 8 chars or entropy < 35 or score <= 2
    if not rules["length_ok"] or entropy < 35.0 or rule_score <= 2:
        return "WEAK", COLOR_RED

    # Strong criteria: 12+ chars, entropy >= 60.0, and has at least 5 rule points
    if rules["length_recommended"] and entropy >= 60.0 and rule_score >= 5:
        return "STRONG", COLOR_GREEN

    # Otherwise medium
    return "MEDIUM", COLOR_YELLOW


def analyze_password(password: str, breach_file: str = None, banned_file: str = None, json_output: bool = False):
    """
    Main analysis pipeline for a single password.
    """
    entropy = calculate_shannon_entropy(password)
    rules = check_character_rules(password)
    is_breached, sha1_hash = check_breach(password, breach_file)
    banned_matches = check_banned_words(password, banned_file)
    crack_time = estimate_time_to_crack(password)
    rating, color = evaluate_strength(rules, entropy, is_breached, banned_matches)

    if json_output:
        import json
        result = {
            "password_length": len(password),
            "entropy_bits": entropy,
            "sha1_hash": sha1_hash,
            "is_breached": is_breached,
            "banned_matches": banned_matches,
            "crack_time_estimate": crack_time,
            "rating": rating,
            "rules": rules
        }
        print(json.dumps(result, indent=2))
        return

    # Formatted Terminal Report
    separator = "=" * 55
    print(separator)
    print(f"{COLOR_CYAN}{COLOR_BOLD}   SHELLSHIELD - PASSWORD SECURITY REPORT{COLOR_RESET}")
    print(separator)
    print(f"Password Length     : {len(password)} characters")
    print(f"SHA-1 Hash          : {sha1_hash}")
    print(f"Shannon Entropy     : {entropy} bits")
    print(f"Brute-Force Estimate: {crack_time}")
    
    # Breach status
    if is_breached:
        print(f"Breach Status       : {COLOR_RED}{COLOR_BOLD}[! ALERT !] FOUND IN BREACH DATABASE{COLOR_RESET}")
    else:
        breach_note = " (Checked)" if breach_file else " (Wordlist not specified)"
        print(f"Breach Status       : {COLOR_GREEN}[PASS] Not found in breach list{COLOR_RESET}{breach_note}")

    # Banned words status
    if banned_matches:
        print(f"Banned Word Status  : {COLOR_RED}{COLOR_BOLD}[! ALERT !] Contains: {', '.join(banned_matches)}{COLOR_RESET}")
    else:
        banned_note = " (Checked)" if banned_file else " (Not specified)"
        print(f"Banned Word Status  : {COLOR_GREEN}[PASS] No banned words found{COLOR_RESET}{banned_note}")

    print("-" * 55)
    print("Rule Checklist:")
    def mark(ok: bool) -> str:
        return f"{COLOR_GREEN}[PASS]{COLOR_RESET}" if ok else f"{COLOR_RED}[FAIL]{COLOR_RESET}"

    print(f"  {mark(rules['length_ok'])} Minimum 8 characters")
    print(f"  {mark(rules['length_recommended'])} Recommended 12+ characters")
    print(f"  {mark(rules['has_upper'])} Uppercase letter (A-Z)")
    print(f"  {mark(rules['has_lower'])} Lowercase letter (a-z)")
    print(f"  {mark(rules['has_digit'])} Number (0-9)")
    print(f"  {mark(rules['has_symbol'])} Special symbol (!@#$%^&*)")

    print("-" * 55)
    print(f"Overall Rating      : {color}{COLOR_BOLD}{rating}{COLOR_RESET}")
    print(separator)


def main():
    parser = argparse.ArgumentParser(
        description="ShellShield: Password Strength Analyzer with Breach Verification"
    )
    parser.add_argument(
        "-p", "--password",
        type=str,
        help="Password string to analyze"
    )
    parser.add_argument(
        "-b", "--breach-list",
        nargs="+",
        default=None,
        help="Path(s) to file(s) containing breached passwords or SHA-1 hashes"
    )
    parser.add_argument(
        "-w", "--banned-words",
        type=str,
        default=None,
        help="Path to file containing custom banned words/dictionary"
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Output results in JSON format (useful for bash scripts)"
    )

    args = parser.parse_args()

    # If password not provided as CLI flag, read from stdin (keyboard or pipe)
    if args.password:
        pwd = args.password
    else:
        # Check if input is coming from pipe or prompt user interactively
        if not sys.stdin.isatty():
            pwd = sys.stdin.readline().rstrip("\r\n")
        else:
            try:
                pwd = input("Enter password to analyze: ")
            except (KeyboardInterrupt, EOFError):
                print("\nOperation cancelled.")
                sys.exit(0)

    if not pwd:
        print(f"{COLOR_RED}Error: Empty password provided.{COLOR_RESET}")
        sys.exit(1)

    analyze_password(pwd, breach_file=args.breach_list, banned_file=args.banned_words, json_output=args.json)


if __name__ == "__main__":
    main()
