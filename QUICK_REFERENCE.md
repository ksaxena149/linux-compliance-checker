# Compliance Checker - Quick Reference

## Command Output Matching Modes

The `COMMAND_OUTPUT` rule type supports three different matching modes:

### 1. **Exact Match** (Default)
Compares output exactly as-is:
```
COMMAND_OUTPUT|SELinux should be enforcing|getenforce 2>/dev/null|Enforcing
```
✅ Passes if: output == "Enforcing"
❌ Fails if: output == "Permissive" or anything else

### 2. **Wildcard `*`** (Any Non-Empty Value)
Use `*` as expected value to accept any non-empty output:
```
COMMAND_OUTPUT|System should have a hostname|hostname|*
```
✅ Passes if: output is any non-empty string (e.g., "arch", "server1", "localhost")
❌ Fails if: output is empty or command fails

### 3. **Regex Pattern** (Advanced Matching)
Enclose pattern in forward slashes for regex matching:
```
COMMAND_OUTPUT|Kernel should be version 5.x or 6.x|uname -r|/^[56]\./
```
✅ Passes if: output matches regex pattern (e.g., "5.15.0", "6.17.7-arch1-1")
❌ Fails if: output doesn't match (e.g., "4.19.0", "7.0.0")

## Common Patterns

### Check for Version Numbers
```
COMMAND_OUTPUT|Python 3.x installed|python3 --version|/Python 3\./
COMMAND_OUTPUT|Node.js installed|node --version|/^v[0-9]+\./
```

### Check for Any Value (System Has Configuration)
```
COMMAND_OUTPUT|System timezone is set|timedatectl show -p Timezone --value|*
COMMAND_OUTPUT|Default shell exists|echo $SHELL|*
```

### Check for Specific Patterns
```
COMMAND_OUTPUT|IPv4 address configured|hostname -I|/[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/
COMMAND_OUTPUT|System uptime|uptime|/up/
```

## Usage Examples

### Terminal Output (Default)
```bash
sudo ./compliance_checker.sh
```

### Generate JSON Report
```bash
sudo ./compliance_checker.sh compliance_rules.conf json
```

### Generate CSV Report
```bash
sudo ./compliance_checker.sh compliance_rules.conf csv
```

### Custom Config File
```bash
sudo ./compliance_checker.sh my_custom_rules.conf
```

## Exit Codes

- `0` = All checks passed (100% compliance)
- `1` = One or more checks failed or config file not found

## Tips

1. **Wildcard for existence**: Use `*` when you just need to verify something exists/is configured
2. **Regex for flexibility**: Use `/pattern/` for version ranges or complex patterns
3. **Exact match for security**: Use exact strings for critical security configurations
4. **Test your patterns**: Run individual commands first to see their output format
5. **Escape special chars**: In regex patterns, escape special characters like `\.` for literal dots

## Common Issues

### Issue: Command with pipes not working
❌ **Wrong:**
```
COMMAND_OUTPUT|Check bash|bash --version | head -1|/version/
```

✅ **Right:** Put the entire command in the TARGET field, not split across fields:
```
COMMAND_OUTPUT|Check bash|bash --version 2>&1 | head -1|/version/
```

Or better yet, use built-in command options:
```
COMMAND_OUTPUT|Check bash|bash --version|/version [4-9]\./
```

### Issue: Regex not matching
Make sure:
- Pattern is enclosed in `/pattern/`
- Special characters are escaped: `\.` `\(` `\)`
- Test pattern with: `[[ "output" =~ pattern ]] && echo match`

### Issue: Wildcard not working
- Must be exactly `*` (single asterisk)
- No spaces: `*` not ` * ` or `* `
- Case-sensitive

## All Rule Types Summary

| Rule Type | Purpose | Example |
|-----------|---------|---------|
| `FILE_CONTENT` | Check file contains text | SSH config settings |
| `FILE_PERM` | Check file permissions | /etc/shadow should be 600 |
| `SERVICE_STATUS` | Check systemd service | sshd should be active |
| `COMMAND_OUTPUT` | Check command output | System hostname, versions |
| `FILE_EXISTS` | Check file existence | Security-sensitive files |
| `PORT_LISTEN` | Check listening ports | Port 22 open, 23 closed |
| `PACKAGE_INSTALLED` | Check packages | openssh installed |

