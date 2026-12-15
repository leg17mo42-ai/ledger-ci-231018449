#!/usr/bin/env bash

failures=0

check_structure() {
    local dir

    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            echo "[PASS] Directory exists: $dir"
        else
            echo "[FAIL] Missing directory: $dir"
            ((failures++))
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        echo "[PASS] Expected output file exists"
    else
        echo "[FAIL] Missing tests/expected_output.txt"
        ((failures++))
    fi
}

check_scripts() {
    local script first_line

    for script in scripts/*.sh; do
        [[ -f "$script" ]] || continue

        IFS= read -r first_line < "$script"

        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            echo "[PASS] Shebang: $script"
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
            echo "[PASS] Syntax: $script"
        else
            echo "[FAIL] Syntax error: $script"
            ((failures++))
        fi
    done
}

check_secrets() {
    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "[FAIL] Potential secrets found"
        ((failures++))
    else
        echo "[PASS] No secrets found"
    fi
}

check_batches() {
    local file tx_id category status amount extra
    local row=0

    for file in batches/*.csv; do
        [[ -f "$file" ]] || continue

        if [[ ! -s "$file" ]]; then
            echo "[FAIL] Empty CSV: $file"
            ((failures++))
            continue
        fi

        row=0
        while IFS=, read -r tx_id category status amount extra; do
            ((row++))

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid column count or empty field: $file row $row"
                ((failures++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status: $file row $row"
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "[FAIL] Invalid amount: $file row $row"
                ((failures++))
            fi
        done < "$file"
    done
}

check_functional_test() {
    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test"
    else
        echo "[FAIL] Functional test"
        ((failures++))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
