#!/bin/bash

##############################################################################
# System Configuration Compliance Checker
# Description: Checks live system against defined compliance rules
# Usage: ./compliance_checker.sh [config_file] [output_format]
##############################################################################

set -o pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
TOTAL_RULES=0
PASSED_RULES=0
FAILED_RULES=0
SKIPPED_RULES=0

# Configuration
CONFIG_FILE="${1:-compliance_rules.conf}"
OUTPUT_FORMAT="${2:-terminal}" # terminal, json, or csv
REPORT_FILE="compliance_report_$(date +%Y%m%d_%H%M%S).txt"
JSON_REPORT="compliance_report_$(date +%Y%m%d_%H%M%S).json"
CSV_REPORT="compliance_report_$(date +%Y%m%d_%H%M%S).csv"

# Arrays to store results
declare -a RESULTS_DESCRIPTION=()
declare -a RESULTS_STATUS=()
declare -a RESULTS_EXPECTED=()
declare -a RESULTS_ACTUAL=()

##############################################################################
# Utility Functions
##############################################################################

print_header() {
    echo -e "${BLUE}============================================================${NC}"
    echo -e "${BLUE}  System Configuration Compliance Checker${NC}"
    echo -e "${BLUE}  Date: $(date)${NC}"
    echo -e "${BLUE}  Config File: $CONFIG_FILE${NC}"
    echo -e "${BLUE}============================================================${NC}"
    echo
}

log_result() {
    local description="$1"
    local status="$2"
    local expected="$3"
    local actual="$4"
    
    RESULTS_DESCRIPTION+=("$description")
    RESULTS_STATUS+=("$status")
    RESULTS_EXPECTED+=("$expected")
    RESULTS_ACTUAL+=("$actual")
}

print_result() {
    local description="$1"
    local status="$2"
    local expected="$3"
    local actual="$4"
    
    if [ "$status" == "PASS" ]; then
        echo -e "${GREEN}[✓ PASS]${NC} $description"
        [ -n "$expected" ] && echo -e "         Expected: $expected"
        [ -n "$actual" ] && echo -e "         Actual: $actual"
    elif [ "$status" == "FAIL" ]; then
        echo -e "${RED}[✗ FAIL]${NC} $description"
        [ -n "$expected" ] && echo -e "         Expected: $expected"
        [ -n "$actual" ] && echo -e "         Actual: $actual"
    else
        echo -e "${YELLOW}[⊘ SKIP]${NC} $description - $actual"
    fi
    echo
}

##############################################################################
# Rule Checking Functions
##############################################################################

check_file_content() {
    local description="$1"
    local file_path="$2"
    local expected_value="$3"
    
    if [ ! -f "$file_path" ]; then
        log_result "$description" "SKIP" "$expected_value" "File not found: $file_path"
        print_result "$description" "SKIP" "$expected_value" "File not found: $file_path"
        ((SKIPPED_RULES++))
        return
    fi
    
    if grep -q "^[[:space:]]*${expected_value}" "$file_path" 2>/dev/null || \
       grep -q "^[[:space:]]*#.*${expected_value}" "$file_path" 2>/dev/null; then
        # Found but might be commented
        local uncommented=$(grep "^[[:space:]]*${expected_value}" "$file_path" 2>/dev/null | grep -v "^[[:space:]]*#")
        if [ -n "$uncommented" ]; then
            log_result "$description" "PASS" "$expected_value" "Found (uncommented)"
            print_result "$description" "PASS" "$expected_value" "Found (uncommented)"
            ((PASSED_RULES++))
        else
            log_result "$description" "FAIL" "$expected_value" "Found but commented out"
            print_result "$description" "FAIL" "$expected_value" "Found but commented out"
            ((FAILED_RULES++))
        fi
    else
        log_result "$description" "FAIL" "$expected_value" "Not found in file"
        print_result "$description" "FAIL" "$expected_value" "Not found in file"
        ((FAILED_RULES++))
    fi
}

check_file_permissions() {
    local description="$1"
    local file_path="$2"
    local expected_perm="$3"
    
    if [ ! -e "$file_path" ]; then
        log_result "$description" "SKIP" "$expected_perm" "File not found: $file_path"
        print_result "$description" "SKIP" "$expected_perm" "File not found: $file_path"
        ((SKIPPED_RULES++))
        return
    fi
    
    local actual_perm=$(stat -c "%a" "$file_path" 2>/dev/null)
    
    if [ "$actual_perm" == "$expected_perm" ]; then
        log_result "$description" "PASS" "$expected_perm" "$actual_perm"
        print_result "$description" "PASS" "$expected_perm" "$actual_perm"
        ((PASSED_RULES++))
    else
        log_result "$description" "FAIL" "$expected_perm" "$actual_perm"
        print_result "$description" "FAIL" "$expected_perm" "$actual_perm"
        ((FAILED_RULES++))
    fi
}

check_service_status() {
    local description="$1"
    local service_name="$2"
    local expected_status="$3"
    
    if ! command -v systemctl &> /dev/null; then
        log_result "$description" "SKIP" "$expected_status" "systemctl not available"
        print_result "$description" "SKIP" "$expected_status" "systemctl not available"
        ((SKIPPED_RULES++))
        return
    fi
    
    local actual_status=$(systemctl is-active "$service_name" 2>/dev/null)
    
    if [ "$actual_status" == "$expected_status" ]; then
        log_result "$description" "PASS" "$expected_status" "$actual_status"
        print_result "$description" "PASS" "$expected_status" "$actual_status"
        ((PASSED_RULES++))
    else
        log_result "$description" "FAIL" "$expected_status" "$actual_status"
        print_result "$description" "FAIL" "$expected_status" "$actual_status"
        ((FAILED_RULES++))
    fi
}

check_command_output() {
    local description="$1"
    local command="$2"
    local expected_output="$3"
    
    local actual_output=$(eval "$command" 2>/dev/null | tr -d '\n' | xargs)
    local exit_code=$?
    
    if [ $exit_code -ne 0 ]; then
        log_result "$description" "SKIP" "$expected_output" "Command failed or not available"
        print_result "$description" "SKIP" "$expected_output" "Command failed or not available"
        ((SKIPPED_RULES++))
        return
    fi
    
    local match=false
    local match_type="exact"
    
    # Handle wildcard - any non-empty value is acceptable
    if [ "$expected_output" == "*" ]; then
        if [ -n "$actual_output" ]; then
            match=true
            match_type="any non-empty"
        fi
    # Handle regex patterns (enclosed in forward slashes)
    elif [[ "$expected_output" =~ ^/.*/$ ]]; then
        local pattern="${expected_output:1:${#expected_output}-2}"
        if [[ "$actual_output" =~ $pattern ]]; then
            match=true
            match_type="regex match"
        fi
    # Handle exact match
    elif [ "$actual_output" == "$expected_output" ]; then
        match=true
        match_type="exact"
    fi
    
    if [ "$match" == "true" ]; then
        log_result "$description" "PASS" "$expected_output" "$actual_output"
        print_result "$description" "PASS" "$expected_output" "$actual_output"
        ((PASSED_RULES++))
    else
        log_result "$description" "FAIL" "$expected_output" "$actual_output"
        print_result "$description" "FAIL" "$expected_output" "$actual_output"
        ((FAILED_RULES++))
    fi
}

check_file_exists() {
    local description="$1"
    local file_path="$2"
    local should_exist="$3"
    
    if [ -e "$file_path" ]; then
        if [ "$should_exist" == "true" ]; then
            log_result "$description" "PASS" "Should exist" "Exists"
            print_result "$description" "PASS" "Should exist" "Exists"
            ((PASSED_RULES++))
        else
            log_result "$description" "FAIL" "Should not exist" "Exists"
            print_result "$description" "FAIL" "Should not exist" "Exists"
            ((FAILED_RULES++))
        fi
    else
        if [ "$should_exist" == "false" ]; then
            log_result "$description" "PASS" "Should not exist" "Does not exist"
            print_result "$description" "PASS" "Should not exist" "Does not exist"
            ((PASSED_RULES++))
        else
            log_result "$description" "FAIL" "Should exist" "Does not exist"
            print_result "$description" "FAIL" "Should exist" "Does not exist"
            ((FAILED_RULES++))
        fi
    fi
}

check_port_listening() {
    local description="$1"
    local port="$2"
    local should_listen="$3"
    
    if ! command -v ss &> /dev/null && ! command -v netstat &> /dev/null; then
        log_result "$description" "SKIP" "$should_listen" "Neither ss nor netstat available"
        print_result "$description" "SKIP" "$should_listen" "Neither ss nor netstat available"
        ((SKIPPED_RULES++))
        return
    fi
    
    local is_listening=false
    if command -v ss &> /dev/null; then
        if ss -tunlp 2>/dev/null | grep -q ":$port "; then
            is_listening=true
        fi
    else
        if netstat -tunlp 2>/dev/null | grep -q ":$port "; then
            is_listening=true
        fi
    fi
    
    if [ "$is_listening" == "true" ] && [ "$should_listen" == "true" ]; then
        log_result "$description" "PASS" "Should be listening" "Listening"
        print_result "$description" "PASS" "Should be listening" "Listening"
        ((PASSED_RULES++))
    elif [ "$is_listening" == "false" ] && [ "$should_listen" == "false" ]; then
        log_result "$description" "PASS" "Should not be listening" "Not listening"
        print_result "$description" "PASS" "Should not be listening" "Not listening"
        ((PASSED_RULES++))
    else
        if [ "$should_listen" == "true" ]; then
            log_result "$description" "FAIL" "Should be listening" "Not listening"
            print_result "$description" "FAIL" "Should be listening" "Not listening"
        else
            log_result "$description" "FAIL" "Should not be listening" "Listening"
            print_result "$description" "FAIL" "Should not be listening" "Listening"
        fi
        ((FAILED_RULES++))
    fi
}

check_package_installed() {
    local description="$1"
    local package_name="$2"
    local should_be_installed="$3"
    
    local is_installed=false
    
    # Check with different package managers
    if command -v dpkg &> /dev/null; then
        if dpkg -l "$package_name" 2>/dev/null | grep -q "^ii"; then
            is_installed=true
        fi
    elif command -v rpm &> /dev/null; then
        if rpm -q "$package_name" &>/dev/null; then
            is_installed=true
        fi
    elif command -v pacman &> /dev/null; then
        if pacman -Q "$package_name" &>/dev/null; then
            is_installed=true
        fi
    else
        log_result "$description" "SKIP" "$should_be_installed" "No supported package manager found"
        print_result "$description" "SKIP" "$should_be_installed" "No supported package manager found"
        ((SKIPPED_RULES++))
        return
    fi
    
    if [ "$is_installed" == "true" ] && [ "$should_be_installed" == "true" ]; then
        log_result "$description" "PASS" "Should be installed" "Installed"
        print_result "$description" "PASS" "Should be installed" "Installed"
        ((PASSED_RULES++))
    elif [ "$is_installed" == "false" ] && [ "$should_be_installed" == "false" ]; then
        log_result "$description" "PASS" "Should not be installed" "Not installed"
        print_result "$description" "PASS" "Should not be installed" "Not installed"
        ((PASSED_RULES++))
    else
        if [ "$should_be_installed" == "true" ]; then
            log_result "$description" "FAIL" "Should be installed" "Not installed"
            print_result "$description" "FAIL" "Should be installed" "Not installed"
        else
            log_result "$description" "FAIL" "Should not be installed" "Installed"
            print_result "$description" "FAIL" "Should not be installed" "Installed"
        fi
        ((FAILED_RULES++))
    fi
}

##############################################################################
# Report Generation Functions
##############################################################################

generate_json_report() {
    local json_file="$1"
    
    echo "{" > "$json_file"
    echo "  \"report_date\": \"$(date -Iseconds)\"," >> "$json_file"
    echo "  \"config_file\": \"$CONFIG_FILE\"," >> "$json_file"
    echo "  \"summary\": {" >> "$json_file"
    echo "    \"total_rules\": $TOTAL_RULES," >> "$json_file"
    echo "    \"passed\": $PASSED_RULES," >> "$json_file"
    echo "    \"failed\": $FAILED_RULES," >> "$json_file"
    echo "    \"skipped\": $SKIPPED_RULES" >> "$json_file"
    echo "  }," >> "$json_file"
    echo "  \"results\": [" >> "$json_file"
    
    for i in "${!RESULTS_DESCRIPTION[@]}"; do
        echo "    {" >> "$json_file"
        echo "      \"description\": \"${RESULTS_DESCRIPTION[$i]}\"," >> "$json_file"
        echo "      \"status\": \"${RESULTS_STATUS[$i]}\"," >> "$json_file"
        echo "      \"expected\": \"${RESULTS_EXPECTED[$i]}\"," >> "$json_file"
        echo "      \"actual\": \"${RESULTS_ACTUAL[$i]}\"" >> "$json_file"
        if [ $i -eq $((${#RESULTS_DESCRIPTION[@]} - 1)) ]; then
            echo "    }" >> "$json_file"
        else
            echo "    }," >> "$json_file"
        fi
    done
    
    echo "  ]" >> "$json_file"
    echo "}" >> "$json_file"
    
    echo -e "\n${GREEN}JSON report saved to: $json_file${NC}"
}

generate_csv_report() {
    local csv_file="$1"
    
    echo "Description,Status,Expected,Actual" > "$csv_file"
    
    for i in "${!RESULTS_DESCRIPTION[@]}"; do
        echo "\"${RESULTS_DESCRIPTION[$i]}\",\"${RESULTS_STATUS[$i]}\",\"${RESULTS_EXPECTED[$i]}\",\"${RESULTS_ACTUAL[$i]}\"" >> "$csv_file"
    done
    
    echo -e "\n${GREEN}CSV report saved to: $csv_file${NC}"
}

print_summary() {
    local compliance_percentage=0
    if [ $TOTAL_RULES -gt 0 ]; then
        compliance_percentage=$(( (PASSED_RULES * 100) / TOTAL_RULES ))
    fi
    
    echo
    echo -e "${BLUE}============================================================${NC}"
    echo -e "${BLUE}  Compliance Summary${NC}"
    echo -e "${BLUE}============================================================${NC}"
    echo -e "Total Rules Checked:  $TOTAL_RULES"
    echo -e "${GREEN}Passed:               $PASSED_RULES${NC}"
    echo -e "${RED}Failed:               $FAILED_RULES${NC}"
    echo -e "${YELLOW}Skipped:              $SKIPPED_RULES${NC}"
    echo -e "Compliance Rate:      ${compliance_percentage}%"
    echo -e "${BLUE}============================================================${NC}"
    
    if [ $FAILED_RULES -eq 0 ] && [ $TOTAL_RULES -gt 0 ]; then
        echo -e "${GREEN}✓ System is fully compliant!${NC}"
    elif [ $FAILED_RULES -gt 0 ]; then
        echo -e "${RED}✗ System has compliance issues that need attention.${NC}"
    fi
    echo
}

##############################################################################
# Main Processing
##############################################################################

process_rules() {
    if [ ! -f "$CONFIG_FILE" ]; then
        echo -e "${RED}Error: Configuration file '$CONFIG_FILE' not found${NC}"
        exit 1
    fi
    
    print_header
    
    while IFS='|' read -r rule_type description target expected_value; do
        # Skip empty lines and comments
        [[ -z "$rule_type" || "$rule_type" =~ ^[[:space:]]*# ]] && continue
        
        ((TOTAL_RULES++))
        
        case "$rule_type" in
            FILE_CONTENT)
                check_file_content "$description" "$target" "$expected_value"
                ;;
            FILE_PERM)
                check_file_permissions "$description" "$target" "$expected_value"
                ;;
            SERVICE_STATUS)
                check_service_status "$description" "$target" "$expected_value"
                ;;
            COMMAND_OUTPUT)
                check_command_output "$description" "$target" "$expected_value"
                ;;
            FILE_EXISTS)
                check_file_exists "$description" "$target" "$expected_value"
                ;;
            PORT_LISTEN)
                check_port_listening "$description" "$target" "$expected_value"
                ;;
            PACKAGE_INSTALLED)
                check_package_installed "$description" "$target" "$expected_value"
                ;;
            *)
                echo -e "${YELLOW}[⊘ SKIP]${NC} Unknown rule type: $rule_type"
                echo
                ((SKIPPED_RULES++))
                ;;
        esac
    done < "$CONFIG_FILE"
    
    print_summary
    
    # Generate reports based on output format
    case "$OUTPUT_FORMAT" in
        json)
            generate_json_report "$JSON_REPORT"
            ;;
        csv)
            generate_csv_report "$CSV_REPORT"
            ;;
        all)
            generate_json_report "$JSON_REPORT"
            generate_csv_report "$CSV_REPORT"
            ;;
        terminal|*)
            # Terminal output is already displayed
            ;;
    esac
    
    # Exit with non-zero if any failures
    if [ $FAILED_RULES -gt 0 ]; then
        exit 1
    fi
}

##############################################################################
# Script Entry Point
##############################################################################

# Check if running as root for certain checks
if [ "$EUID" -ne 0 ]; then
    echo -e "${YELLOW}Warning: Not running as root. Some checks may be skipped.${NC}"
    echo
fi

# Process all rules
process_rules
