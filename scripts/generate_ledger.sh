#!/usr/bin/env bash
set -euo pipefail

target_dir="${1:-batches}"

if [ ! -d "$target_dir" ]; then
  echo "Error: Directory '$target_dir' not found." >&2
  exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
if [ ${#csv_files[@]} -eq 0 ]; then
  echo "Error: No CSV files found in '$target_dir'." >&2
  exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0
high_value_limit=500

elec_tx=0; elec_app=0; elec_iss=0
food_tx=0; food_app=0; food_iss=0
trav_tx=0; trav_app=0; trav_iss=0
soft_tx=0; soft_app=0; soft_iss=0

for file in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount || [ -n "$tx_id" ]; do
    [ -z "$tx_id" ] && continue
    status="${status//$'\r'/}"
    amount="${amount//$'\r'/}"

    total_tx=$((total_tx + 1))

    if [ "$status" = "APPROVED" ]; then
      approved_volume=$((approved_volume + amount))
    fi

    if [ "$status" = "FLAGGED" ] || [ "$status" = "DECLINED" ]; then
      total_issues=$((total_issues + 1))
    fi

    if [ "$amount" -gt "$high_value_limit" ]; then
      high_value_tx=$((high_value_tx + 1))
    fi

    case "$category" in
      electronics)
        elec_tx=$((elec_tx + 1))
        [ "$status" = "APPROVED" ] && elec_app=$((elec_app + amount))
        { [ "$status" = "FLAGGED" ] || [ "$status" = "DECLINED" ]; } && elec_iss=$((elec_iss + 1))
        ;;
      food)
        food_tx=$((food_tx + 1))
        [ "$status" = "APPROVED" ] && food_app=$((food_app + amount))
        { [ "$status" = "FLAGGED" ] || [ "$status" = "DECLINED" ]; } && food_iss=$((food_iss + 1))
        ;;
      travel)
        trav_tx=$((trav_tx + 1))
        [ "$status" = "APPROVED" ] && trav_app=$((trav_app + amount))
        { [ "$status" = "FLAGGED" ] || [ "$status" = "DECLINED" ]; } && trav_iss=$((trav_iss + 1))
        ;;
      software)
        soft_tx=$((soft_tx + 1))
        [ "$status" = "APPROVED" ] && soft_app=$((soft_app + amount))
        { [ "$status" = "FLAGGED" ] || [ "$status" = "DECLINED" ]; } && soft_iss=$((soft_iss + 1))
        ;;
    esac
  done < "$file"
done

elec_tag="[CLEAR]"; [ "$elec_iss" -gt 0 ] && elec_tag="[REVIEW]"
food_tag="[CLEAR]"; [ "$food_iss" -gt 0 ] && food_tag="[REVIEW]"
trav_tag="[CLEAR]"; [ "$trav_iss" -gt 0 ] && trav_tag="[REVIEW]"
soft_tag="[CLEAR]"; [ "$soft_iss" -gt 0 ] && soft_tag="[REVIEW]"

echo "# Payment Ledger Audit Report"
echo "Maintainer ID: 241008565"
echo "High-Value Threshold: >500"
echo ""
echo "## Summary"
echo "- Total Transactions: $total_tx"
echo "- Approved Volume: $approved_volume"
echo "- Flagged or Declined: $total_issues"
echo "- High-Value Transactions: $high_value_tx"
echo ""
echo "## Category Breakdown"
echo "- electronics: $elec_tx tx, $elec_app approved, $elec_iss issues $elec_tag"
echo "- food: $food_tx tx, $food_app approved, $food_iss issues $food_tag"
echo "- travel: $trav_tx tx, $trav_app approved, $trav_iss issues $trav_tag"
echo "- software: $soft_tx tx, $soft_app approved, $soft_iss issues $soft_tag"
