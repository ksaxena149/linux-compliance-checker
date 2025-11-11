# System Configuration Compliance Checker

A comprehensive bash script that checks your live system against defined configuration compliance rules and produces detailed pass/fail reports.

## Features

- **Multiple Rule Types**: Support for various compliance checks including:
  - File content validation
  - File permission checks
  - Service status monitoring
  - Command output verification
  - File existence validation
  - Port listening checks
  - Package installation verification

- **Flexible Output Formats**: 
  - Terminal (colored, human-readable)
  - JSON (machine-readable)
  - CSV (spreadsheet-friendly)

- **Comprehensive Reporting**: 
  - Pass/fail status for each rule
  - Expected vs actual values
  - Compliance percentage
  - Summary statistics

## Requirements

- Bash 4.0 or higher
- Root/sudo access (recommended for full system checks)
- Standard Linux utilities: `grep`, `stat`, `systemctl`, etc.

## Installation

1. Clone or download the files:
   ```bash
   chmod +x compliance_checker.sh
   ```

2. (Optional) Edit the configuration file to match your requirements:
   ```bash
   nano compliance_rules.conf
   ```

## Usage

### Basic Usage

Run with default configuration file:
```bash
sudo ./compliance_checker.sh
```

### Specify Custom Configuration File

```bash
sudo ./compliance_checker.sh /path/to/custom_rules.conf
```

### Generate Different Report Formats

Terminal output (default):
```bash
sudo ./compliance_checker.sh compliance_rules.conf terminal
```

JSON report:
```bash
sudo ./compliance_checker.sh compliance_rules.conf json
```

CSV report:
```bash
sudo ./compliance_checker.sh compliance_rules.conf csv
```

All formats:
```bash
sudo ./compliance_checker.sh compliance_rules.conf all
```

## Configuration File Format

The configuration file (`compliance_rules.conf`) uses a pipe-delimited format:

```
RULE_TYPE|DESCRIPTION|TARGET|EXPECTED_VALUE
```

### Rule Types

#### 1. FILE_CONTENT
Checks if a file contains the expected content.

```
FILE_CONTENT|SSH Protocol should be 2|/etc/ssh/sshd_config|Protocol 2
```

#### 2. FILE_PERM
Checks file permissions (in octal format).

```
FILE_PERM|/etc/shadow should have 600 permissions|/etc/shadow|600
```

#### 3. SERVICE_STATUS
Checks if a systemd service is in the expected state.

```
SERVICE_STATUS|SSH service should be running|sshd|active
```

#### 4. COMMAND_OUTPUT
Executes a command and checks if output matches expected value.

Supports three matching modes:
- **Exact match**: Exact string comparison
- **Wildcard `*`**: Any non-empty output is acceptable
- **Regex patterns**: Enclosed in forward slashes `/pattern/`

```
# Exact match
COMMAND_OUTPUT|SELinux should be enforcing|getenforce 2>/dev/null|Enforcing

# Wildcard - any non-empty value passes
COMMAND_OUTPUT|System should have a hostname|hostname|*

# Regex pattern matching
COMMAND_OUTPUT|Kernel version should be 5.x or 6.x|uname -r|/^[56]\./
```

#### 5. FILE_EXISTS
Checks if a file or directory exists (or doesn't exist).

```
FILE_EXISTS|/etc/passwd should exist|/etc/passwd|true
FILE_EXISTS|/tmp/suspicious_file should not exist|/tmp/suspicious_file|false
```

#### 6. PORT_LISTEN
Checks if a port is listening (or not listening).

```
PORT_LISTEN|SSH port 22 should be listening|22|true
PORT_LISTEN|Telnet port 23 should not be listening|23|false
```

#### 7. PACKAGE_INSTALLED
Checks if a package is installed (or not installed).

```
PACKAGE_INSTALLED|openssh-server should be installed|openssh-server|true
PACKAGE_INSTALLED|telnet should not be installed|telnet|false
```

### Comments

Lines starting with `#` are treated as comments and ignored:

```
# This is a comment
# SSH Configuration Rules
FILE_CONTENT|SSH Protocol should be 2|/etc/ssh/sshd_config|Protocol 2
```

## Example Output

### Terminal Output

```
============================================================
  System Configuration Compliance Checker
  Date: Mon Nov 10 10:30:45 AM PST 2025
  Config File: compliance_rules.conf
============================================================

[✓ PASS] SSH Protocol should be 2
         Expected: Protocol 2
         Actual: Found (uncommented)

[✗ FAIL] /etc/shadow should have 600 permissions
         Expected: 600
         Actual: 644

[⊘ SKIP] Firewall should be active - systemctl not available

============================================================
  Compliance Summary
============================================================
Total Rules Checked:  10
Passed:               7
Failed:               2
Skipped:              1
Compliance Rate:      70%
============================================================
✗ System has compliance issues that need attention.
```

### JSON Output

```json
{
  "report_date": "2025-11-10T10:30:45-08:00",
  "config_file": "compliance_rules.conf",
  "summary": {
    "total_rules": 10,
    "passed": 7,
    "failed": 2,
    "skipped": 1
  },
  "results": [
    {
      "description": "SSH Protocol should be 2",
      "status": "PASS",
      "expected": "Protocol 2",
      "actual": "Found (uncommented)"
    }
  ]
}
```

## Exit Codes

- `0`: All checks passed (or only skipped checks)
- `1`: One or more checks failed
- `1`: Configuration file not found

## Customization

### Adding New Rule Types

To add a new rule type, edit `compliance_checker.sh`:

1. Create a new checking function following the pattern:
   ```bash
   check_new_rule_type() {
       local description="$1"
       local target="$2"
       local expected_value="$3"
       
       # Your checking logic here
       
       log_result "$description" "PASS/FAIL" "$expected_value" "$actual_value"
       print_result "$description" "PASS/FAIL" "$expected_value" "$actual_value"
       ((PASSED_RULES++)) # or FAILED_RULES++ or SKIPPED_RULES++
   }
   ```

2. Add a case in the `process_rules()` function:
   ```bash
   NEW_RULE_TYPE)
       check_new_rule_type "$description" "$target" "$expected_value"
       ;;
   ```

### Creating Custom Rule Sets

You can create multiple configuration files for different compliance standards:

- `pci_dss_rules.conf` - PCI DSS compliance
- `hipaa_rules.conf` - HIPAA compliance
- `cis_benchmark.conf` - CIS Benchmark compliance
- `custom_rules.conf` - Your organization's custom rules

## Best Practices

1. **Run as root**: Many system checks require elevated privileges
2. **Test rules**: Verify each rule works correctly before deploying
3. **Document rules**: Add comments explaining why each rule exists
4. **Version control**: Keep your rule files in version control
5. **Regular checks**: Run compliance checks regularly (e.g., via cron)
6. **Review failures**: Investigate and remediate all failures promptly

## Automation

### Cron Job Example

Run compliance checks daily at 2 AM and email results:

```bash
0 2 * * * /path/to/compliance_checker.sh /path/to/rules.conf all 2>&1 | mail -s "Compliance Report" admin@example.com
```

### Integration with CI/CD

```bash
#!/bin/bash
if ! ./compliance_checker.sh compliance_rules.conf; then
    echo "Compliance check failed!"
    exit 1
fi
```

## Troubleshooting

### Script shows "SKIP" for many rules

- Ensure you're running with sudo/root privileges
- Check that required commands are installed (systemctl, ss, etc.)
- Verify file paths exist

### Permission denied errors

- Run the script with sudo: `sudo ./compliance_checker.sh`
- Check file permissions on the config file

### No output or errors

- Verify the config file format is correct
- Check for syntax errors in custom rules
- Ensure the script has execute permissions
