#!/usr/bin/env bash
set -uo pipefail

failures=0

check_structure() {
  for dir in batches scripts tests/sample_batches; do
    if [ ! -d "$dir" ]; then
      echo "FAIL [Structure]: Missing directory $dir"
      failures=$((failures + 1))
    fi
  done
  if [ ! -f "tests/expected_output.txt" ]; then
    echo "FAIL [Structure]: Missing tests/expected_output.txt"
    failures=$((failures + 1))
  fi
}

check_scripts() {
  for script in scripts/generate_ledger.sh scripts/check_ledger.sh; do
    if [ ! -f "$script" ]; then
      echo "FAIL [Scripts]: Missing $script"
      failures=$((failures + 1))
      continue
    fi
    if [ ! -x "$script" ]; then
      echo "FAIL [Scripts]: $script is not executable"
      failures=$((failures + 1))
    fi
    first_line=$(head -n 1 "$script")
    if [ "$first_line" != "#!/usr/bin/env bash" ]; then
      echo "FAIL [Scripts]: Invalid shebang in $script"
      failures=$((failures + 1))
    fi
    if ! bash -n "$script"; then
      echo "FAIL [Scripts]: Syntax error in $script"
      failures=$((failures + 1))
    fi
  done
}

check_secrets() {
  if grep -rnE "(CARD_NUMBER|CVV|SECRET_KEY|API_KEY|PASSWORD)=" batches/ scripts/ tests/ 2>/dev/null; then
    echo "FAIL [Security]: Hardcoded secret pattern detected"
    failures=$((failures + 1))
  fi
}

check_batches() {
  shopt -s nullglob
  files=(batches/*.csv)
  if [ ${#files[@]} -eq 0 ]; then
    echo "FAIL [Batches]: No CSV files found in batches/"
    failures=$((failures + 1))
    return
  fi

  for file in "${files[@]}"; do
    line_num=0
    while IFS=, read -r tx_id category status amount extra || [ -n "$tx_id" ]; do
      line_num=$((line_num + 1))
      [ -z "$tx_id" ] && continue
      status="${status//$'\r'/}"
      amount="${amount//$'\r'/}"

      if [ -n "${extra:-}" ] || [ -z "$category" ] || [ -z "$status" ] || [ -z "$amount" ]; then
        echo "FAIL [Batches]: Invalid column count in $file line $line_num"
        failures=$((failures + 1))
      fi

      case "$status" in
        APPROVED|FLAGGED|DECLINED) ;;
        *)
          echo "FAIL [Batches]: Invalid status '$status' in $file line $line_num"
          failures=$((failures + 1))
          ;;
      esac

      if ! [[ "$amount" =~ ^[1-9][0-9]*$ ]]; then
        echo "FAIL [Batches]: Invalid amount '$amount' in $file line $line_num"
        failures=$((failures + 1))
      fi
    done < "$file"
  done
}

check_functional() {
  if [ -x "scripts/generate_ledger.sh" ] && [ -f "tests/expected_output.txt" ]; then
    actual_output=$(./scripts/generate_ledger.sh tests/sample_batches)
    expected_output=$(cat tests/expected_output.txt)
    if [ "$actual_output" != "$expected_output" ]; then
      echo "FAIL [Functional]: Sample output does not match tests/expected_output.txt"
      failures=$((failures + 1))
    fi
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional

if [ "$failures" -eq 0 ]; then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: FAILED WITH $failures ERROR(S)!"
  exit 1
fi
