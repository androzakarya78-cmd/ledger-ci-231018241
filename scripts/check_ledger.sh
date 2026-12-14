#!/usr/bin/env bash

failures=0

check_structure() {
    echo "PHASE 1: Checking project structure..."

    local required_dirs=("batches" "scripts" "tests/sample_batches")

    for dir in "${required_dirs[@]}"; do
        if [[ -d "$dir" ]]; then
            echo "[PASS] Directory exists: $dir"
        else
            echo "[FAIL] Missing directory: $dir"
            ((failures++))
        fi
    done

    if [[ -f "tests/expected_output.txt" ]]; then
        echo "[PASS] Expected output exists"
    else
        echo "[FAIL] Missing expected_output.txt"
        ((failures++))
    fi
}

check_scripts() {
    echo "PHASE 2: Checking scripts..."

    local scripts=("scripts/"*.sh)

    for script in "${scripts[@]}"; do
        if [[ ! -f "$script" ]]; then
            echo "[FAIL] No shell scripts found"
            ((failures++))
            continue
        fi

        local first_line
        IFS= read -r first_line < "$script"

        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            echo "[PASS] Valid shebang: $script"
        else
            echo "[FAIL] Invalid shebang: $script"
            ((failures++))
        fi

        if [[ -x "$script" ]]; then
            echo "[PASS] Executable: $script"
        else
            echo "[FAIL] Not executable: $script"
            ((failures++))
        fi

        if bash -n "$script"; then
            echo "[PASS] Syntax valid: $script"
        else
            echo "[FAIL] Syntax error: $script"
            ((failures++))
        fi
    done
}

check_secrets() {
    echo "PHASE 3: Scanning for secrets..."

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "[FAIL] Potential secret detected!"
        ((failures++))
    else
        echo "[PASS] No secrets found"
    fi
}

check_batches() {
    echo "PHASE 4: Validating CSV batches..."

    local files=("batches/"*.csv)

    for file in "${files[@]}"; do
        if [[ ! -f "$file" ]]; then
            echo "[FAIL] No CSV files found"
            ((failures++))
            continue
        fi

        if [[ ! -s "$file" ]]; then
            echo "[FAIL] Empty CSV: $file"
            ((failures++))
            continue
        fi

        local line_number=0

        while IFS=, read -r tx_id category status amount extra; do
            ((line_number++))

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid columns in $file at line $line_number"
                ((failures++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $file at line $line_number"
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "[FAIL] Invalid amount in $file at line $line_number"
                ((failures++))
            fi

        done < "$file"

        echo "[PASS] Validated: $file"
    done
}

check_functional_test() {
    echo "PHASE 5: Running functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test passed"
    else
        echo "[FAIL] Functional test failed"
        ((failures++))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

echo ""

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
