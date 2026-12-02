#!/usr/bin/env bash
# Creates/refreshes the AWS CLI profile "stackit" so you can browse
# STACKIT Object Storage with:  aws s3 ls --profile stackit
#
# The S3 key is read from the Terraform state of the given folder.
# Re-run after every apply that creates a new credential.
#
# Usage:  scripts/stackit-s3-profile.sh [terraform-dir] [credential-address]
#   terraform-dir       default: current directory
#   credential-address  default: stackit_objectstorage_credential.uploader
set -euo pipefail

DIR="${1:-.}"
ADDR="${2:-stackit_objectstorage_credential.uploader}"
PROFILE="stackit"

values=$(terraform -chdir="$DIR" show -json |
  jq -r --arg a "$ADDR" '.values.root_module.resources[]? | select(.address == $a) | .values')

if [ -z "$values" ]; then
  echo "❌ $ADDR not found in the state of '$DIR'. Did you run terraform apply?" >&2
  exit 1
fi

aws configure set aws_access_key_id     "$(jq -r .access_key        <<<"$values")" --profile "$PROFILE"
aws configure set aws_secret_access_key "$(jq -r .secret_access_key <<<"$values")" --profile "$PROFILE"
aws configure set region                       eu01                                         --profile "$PROFILE"
aws configure set endpoint_url                 https://object.storage.eu01.onstackit.cloud --profile "$PROFILE"
aws configure set s3.addressing_style          path                                         --profile "$PROFILE"
aws configure set request_checksum_calculation when_required                                --profile "$PROFILE"
aws configure set response_checksum_validation when_required                                --profile "$PROFILE"

echo "✅ Profile '$PROFILE' updated from $ADDR in '$DIR'"
echo "   Try: aws s3 ls --profile $PROFILE"
