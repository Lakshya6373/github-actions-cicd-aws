#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../terraform"

read -r -p "Remove GitHub Actions OIDC provider and IAM role? [y/N] " reply
case "${reply}" in
  [yY][eE][sS]|[yY]) ;;
  *) echo "Aborted."; exit 0 ;;
esac

terraform destroy -auto-approve
echo "AWS resources removed. GitHub Actions workflows will no longer have AWS access."
