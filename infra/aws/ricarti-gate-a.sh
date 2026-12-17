#!/usr/bin/env bash
# =====================================================================================================
#  RICARTI DRYWALL — GATE A: secure Preview for website document uploads
#  Run in AWS CloudShell, region Canada (Central) ca-central-1, signed in with AdministratorAccess.
#
#    bash ricarti-gate-a.sh plan       # default. Read-only: shows what exists and what WOULD change
#    bash ricarti-gate-a.sh apply      # makes the Gate A changes (asks you to type APPLY first)
#    bash ricarti-gate-a.sh verify     # read-only checks + a 2-file malware-scan test in pending/ (test files removed)
#    bash ricarti-gate-a.sh rollback   # undoes Gate A (asks you to type ROLLBACK first)
#
#  Safe to run again: every step checks the current state first and skips what is already done.
#  Protects existing data: no object or table item is read, changed or deleted (except the 2 scan-test
#  files that "verify" creates and removes). Existing bucket rules, CORS and policy statements are kept
#  and merged, never replaced. Production website, DNS, Microsoft 365 and Vercel are not touched.
#  Every setting is exported to ~/ricarti-gate-a/backup-<time>/ before anything changes.
# =====================================================================================================
set -Eeuo pipefail
MODE="${1:-plan}"
export AWS_DEFAULT_REGION=ca-central-1 AWS_REGION=ca-central-1 AWS_PAGER=""
REGION=ca-central-1
ACCOUNT=137806983223
BUCKET=ricarti-private-documents-137806983223-ca-central-1-an
TABLE=ricarti-enquiries-preview
STACK=ricarti-website-uploads-preview
TRAIL=ricarti-management-trail
LOGBUCKET=ricarti-cloudtrail-logs-137806983223-ca-central-1
ANALYZER=ricarti-external-access
BUDGET=ricarti-aws-monthly
TEAM=ricarti
PROJECT=ricarti-drywall-website
OIDC_HOST="oidc.vercel.com/${TEAM}"
TAGS=(Company=RicartiDrywall Project=DigitalTransformation Environment=Preview)
WORK="$HOME/ricarti-gate-a"; STAMP="$(date +%Y%m%d-%H%M%S)"; BACKUP="$WORK/backup-$STAMP"
TEST_PREFIX="pending/RD-000000-GATEA/"

B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
say()  { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s[ok]%s %s\n' "$G" "$N" "$*"; }
todo() { printf '  %s[change]%s %s\n' "$Y" "$N" "$*"; }
warn() { printf '  %s[warning]%s %s\n' "$Y" "$N" "$*"; }
die()  { printf '\n%s[STOPPED]%s %s\nNothing further was changed. Send this output to Claude.\n' "$R" "$N" "$*"; exit 1; }
trap 'printf "\n%s[ERROR]%s line %s: %s\nNothing after this step ran. Re-run is safe. Send this output to Claude.\n" "$R" "$N" "$LINENO" "$BASH_COMMAND"' ERR
# act "description" command...   -> plan: prints only; apply/rollback: runs
act() { local d="$1"; shift; if [[ "$MODE" == apply || "$MODE" == rollback ]]; then todo "$d"; "$@" >/dev/null; ok "done"; else todo "WOULD: $d"; fi; }
q() { "$@" 2>/dev/null || true; }   # quiet read; empty when the setting does not exist

case "$MODE" in plan|apply|verify|rollback) ;; *) die "Use: plan | apply | verify | rollback";; esac
command -v jq >/dev/null || die "jq missing (it is preinstalled in CloudShell)"

# ----------------------------------------------------------------------------------------------- 0. preflight
say "0. Preflight (read-only)"
ID=$(aws sts get-caller-identity --output json)
[[ "$(jq -r .Account <<<"$ID")" == "$ACCOUNT" ]] || die "Wrong account: $(jq -r .Account <<<"$ID")"
ARN=$(jq -r .Arn <<<"$ID"); ok "Account $ACCOUNT"
[[ "$ARN" == *AWSReservedSSO_AdministratorAccess* ]] || { [[ "$MODE" == plan || "$MODE" == verify ]] && warn "Not AdministratorAccess ($ARN): plan/verify only" || die "apply/rollback need the AdministratorAccess role (now: $ARN)"; }
[[ "$(aws configure get region || echo "$REGION")" == "$REGION" || "$AWS_REGION" == "$REGION" ]] && ok "Region $REGION"
aws s3api head-bucket --bucket "$BUCKET" >/dev/null 2>&1 || die "Bucket $BUCKET not found or not accessible"
BLOC=$(q aws s3api get-bucket-location --bucket "$BUCKET" --query LocationConstraint --output text)
[[ "$BLOC" == "$REGION" ]] || die "Bucket is in $BLOC, expected $REGION"
ok "Bucket exists in $REGION"
NOBJ=$(aws s3api list-objects-v2 --bucket "$BUCKET" --query 'length(Contents || `[]`)' --output text)
NPEND=$(aws s3api list-objects-v2 --bucket "$BUCKET" --prefix pending/ --query 'length(Contents || `[]`)' --output text)
ok "Bucket holds $NOBJ objects ($NPEND under pending/). Object names are not printed. None will be changed."
TDESC=$(aws dynamodb describe-table --table-name "$TABLE" --output json) || die "Table $TABLE not found"
ok "Table $TABLE: $(jq -r '.Table.TableStatus' <<<"$TDESC"), $(jq -r '.Table.ItemCount' <<<"$TDESC") items (approx.), key $(jq -r '.Table.KeySchema[0].AttributeName' <<<"$TDESC")"
[[ "$(jq -r '.Table.KeySchema[0].AttributeName' <<<"$TDESC")" == enquiryId ]] || die "Table key is not enquiryId"
PLAN_STATE=$(q aws freetier get-account-plan-state --output json)
[[ -n "$PLAN_STATE" ]] && ok "Account plan: $(jq -r '.accountPlanType // .AccountPlanType // "unknown"' <<<"$PLAN_STATE") $(jq -r '.accountPlanStatus // ""' <<<"$PLAN_STATE")" || warn "Account plan not readable from this CLI; GuardDuty step will report if the plan blocks it"

mkdir -p "$BACKUP"
for c in public-access-block bucket-ownership-controls bucket-encryption bucket-versioning bucket-lifecycle-configuration bucket-cors bucket-policy bucket-policy-status bucket-notification-configuration bucket-tagging; do
  q aws s3api "get-$c" --bucket "$BUCKET" --output json >"$BACKUP/s3-$c.json"
done
echo "$TDESC" >"$BACKUP/dynamodb-describe-table.json"
q aws dynamodb describe-time-to-live --table-name "$TABLE" --output json >"$BACKUP/dynamodb-ttl.json"
q aws cloudtrail describe-trails --include-shadow-trails --output json >"$BACKUP/cloudtrail.json"
q aws cloudformation describe-stacks --stack-name "$STACK" --output json >"$BACKUP/stack.json"
ok "Current settings saved to $BACKUP"
ORIG="$WORK/original"
if [[ ! -f "$ORIG/state.json" && ( "$MODE" == plan || "$MODE" == apply ) ]]; then
  # One-time record of the account BEFORE Gate A. Rollback returns to exactly this. Never overwritten.
  mkdir -p "$ORIG"; cp "$BACKUP"/* "$ORIG"/
  jq -n \
    --arg stack "$(q aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text)" \
    --arg trail "$(aws cloudtrail get-trail --name "$TRAIL" >/dev/null 2>&1 && echo yes || echo no)" \
    --arg analyzer "$(aws accessanalyzer get-analyzer --analyzer-name "$ANALYZER" >/dev/null 2>&1 && echo yes || echo no)" \
    --arg logbucket "$(aws s3api head-bucket --bucket "$LOGBUCKET" >/dev/null 2>&1 && echo yes || echo no)" \
    --arg gsi1 "$(jq -r '[.Table.GlobalSecondaryIndexes[]?|select(.IndexName=="gsi1")]|length' <<<"$TDESC")" \
    --arg ttl "$(q aws dynamodb describe-time-to-live --table-name "$TABLE" --query TimeToLiveDescription.TimeToLiveStatus --output text)" \
    --arg versioning "$(q aws s3api get-bucket-versioning --bucket "$BUCKET" --query Status --output text)" \
    '{recorded: (now|todate), stack: $stack, trail: $trail, analyzer: $analyzer, logbucket: $logbucket, gsi1: $gsi1, ttl: $ttl, versioning: $versioning}' >"$ORIG/state.json"
  ok "Pre-Gate A state recorded once in $ORIG (used by rollback)"
fi

# Shared values -------------------------------------------------------------------------------------
UPLOAD_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/ricarti-website-uploads-preview"
SCAN_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/ricarti-guardduty-s3-malware-scan"
OIDC_ARN="arn:aws:iam::${ACCOUNT}:oidc-provider/${OIDC_HOST}"
OUR_LIFECYCLE='[
 {"ID":"ricarti-abort-incomplete-uploads-1-day","Status":"Enabled","Filter":{"Prefix":"pending/"},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}},
 {"ID":"ricarti-delete-infected-files-7-days","Status":"Enabled","Filter":{"Tag":{"Key":"GuardDutyMalwareScanStatus","Value":"THREATS_FOUND"}},"Expiration":{"Days":7}},
 {"ID":"ricarti-old-versions-30-days","Status":"Enabled","Filter":{"Prefix":"pending/"},"NoncurrentVersionExpiration":{"NoncurrentDays":30}}]'
OUR_CORS='[{"ID":"ricarti-website-uploads","AllowedMethods":["PUT"],"AllowedHeaders":["content-type"],"ExposeHeaders":["ETag"],"MaxAgeSeconds":3000,
 "AllowedOrigins":["https://ricartidrywall.ca","https://www.ricartidrywall.ca","https://ricarti-drywall-website-*-ricarti.vercel.app"]}]'
OUR_POLICY=$(jq -n --arg b "$BUCKET" --arg a "$ACCOUNT" '[
 {"Sid":"RicartiDenyInsecureTransport","Effect":"Deny","Principal":"*","Action":"s3:*",
  "Resource":["arn:aws:s3:::\($b)","arn:aws:s3:::\($b)/*"],"Condition":{"Bool":{"aws:SecureTransport":"false"}}},
 {"Sid":"RicartiDownloadOnlyCleanUploads","Effect":"Deny","Principal":"*","Action":["s3:GetObject","s3:GetObjectVersion"],
  "Resource":"arn:aws:s3:::\($b)/pending/*",
  "Condition":{"StringNotEquals":{"s3:ExistingObjectTag/GuardDutyMalwareScanStatus":"NO_THREATS_FOUND"},
               "ArnNotLike":{"aws:PrincipalArn":["arn:aws:iam::\($a):role/ricarti-website-uploads-*","arn:aws:iam::\($a):role/ricarti-guardduty-s3-malware-scan"]}}}]')

# ======================================================================================== ROLLBACK
if [[ "$MODE" == rollback ]]; then
  say "ROLLBACK — return to the exact pre-Gate A state recorded in $WORK/original"
  [[ -f "$WORK/original/state.json" ]] || die "No pre-Gate A record found; nothing to roll back to"
  O="$WORK/original"; S=$(cat "$O/state.json"); st() { jq -r ".$1" <<<"$S"; }
  echo "  Recorded: $(st recorded). Files in the bucket and items in the table are never touched."
  echo "  First set RD_UPLOADS_ENABLED=false in Vercel (Preview) and redeploy, so no upload is in progress."
  read -r -p "Type ROLLBACK to continue: " A; [[ "$A" == ROLLBACK ]] || die "Cancelled"
  # Stack: only if Gate A created it. Its contents were all new (a pre-existing OIDC provider or budget is never in it).
  if [[ -z "$(st stack)" ]] && aws cloudformation describe-stacks --stack-name "$STACK" >/dev/null 2>&1; then
    act "Delete stack $STACK (upload role, scan role, malware plan; OIDC provider and budget only if Gate A created them)" aws cloudformation delete-stack --stack-name "$STACK"
    aws cloudformation wait stack-delete-complete --stack-name "$STACK"; ok "stack deleted"
  fi
  # Bucket lists: remove only entries Gate A added; anything that existed before (or was added since by someone else) stays.
  ids() { jq -r "$2" "$O/$1" 2>/dev/null | sort -u; }
  OLDSIDS=$(ids s3-bucket-policy.json '.Policy|fromjson|.Statement[].Sid // empty')
  POL=$(q aws s3api get-bucket-policy --bucket "$BUCKET" --query Policy --output text)
  if [[ -n "$POL" ]]; then
    REST=$(jq --arg keep "$OLDSIDS" '.Statement |= map(select(((.Sid // "") | startswith("Ricarti") | not) or ((.Sid // "") as $s | ($keep|split("\n")|index($s)))))' <<<"$POL")
    if [[ "$(jq -S . <<<"$REST")" != "$(jq -S . <<<"$POL")" ]]; then
      if [[ "$(jq '.Statement|length' <<<"$REST")" == 0 ]]; then act "Remove bucket policy (it held only Gate A statements)" aws s3api delete-bucket-policy --bucket "$BUCKET"
      else act "Remove Gate A statements from bucket policy" aws s3api put-bucket-policy --bucket "$BUCKET" --policy "$REST"; fi
    fi
  fi
  OLDCORS=$(ids s3-bucket-cors.json '.CORSRules[].ID // empty')
  CORS=$(q aws s3api get-bucket-cors --bucket "$BUCKET" --output json)
  if [[ -n "$CORS" ]]; then
    REST=$(jq --arg keep "$OLDCORS" '.CORSRules | map(select((.ID // "") != "ricarti-website-uploads" or ($keep|split("\n")|index("ricarti-website-uploads"))))' <<<"$CORS")
    if [[ "$(jq -S . <<<"$REST")" != "$(jq -S .CORSRules <<<"$CORS")" ]]; then
      if [[ "$REST" == "[]" ]]; then act "Remove CORS (it held only the Gate A rule)" aws s3api delete-bucket-cors --bucket "$BUCKET"
      else act "Remove Gate A CORS rule" aws s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "{\"CORSRules\":$REST}"; fi
    fi
  fi
  OLDLC=$(ids s3-bucket-lifecycle-configuration.json '.Rules[].ID // empty')
  LC=$(q aws s3api get-bucket-lifecycle-configuration --bucket "$BUCKET" --output json)
  if [[ -n "$LC" ]]; then
    REST=$(jq --arg keep "$OLDLC" '.Rules | map(select(((.ID // "") | startswith("ricarti-") | not) or ((.ID // "") as $s | ($keep|split("\n")|index($s)))))' <<<"$LC")
    if [[ "$(jq -S . <<<"$REST")" != "$(jq -S .Rules <<<"$LC")" ]]; then
      if [[ "$REST" == "[]" ]]; then act "Remove lifecycle (it held only Gate A rules)" aws s3api delete-bucket-lifecycle --bucket "$BUCKET"
      else act "Remove Gate A lifecycle rules" aws s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration "{\"Rules\":$REST}"; fi
    fi
  fi
  # Bucket settings: back to their recorded values.
  ORIGN=$(jq -c 'del(.ResponseMetadata)' "$O/s3-bucket-notification-configuration.json" 2>/dev/null || echo '{}'); ORIGN=${ORIGN:-'{}'}
  CURN=$(q aws s3api get-bucket-notification-configuration --bucket "$BUCKET" --output json); CURN=${CURN:-'{}'}
  [[ "$(jq -S . <<<"$CURN")" == "$(jq -S . <<<"$ORIGN")" ]] || act "Restore bucket event notifications (set by the malware plan)" aws s3api put-bucket-notification-configuration --bucket "$BUCKET" --notification-configuration "$ORIGN"
  if [[ "$(st versioning)" != Enabled && "$(q aws s3api get-bucket-versioning --bucket "$BUCKET" --query Status --output text)" == Enabled ]]; then
    act "Suspend versioning (it was off before; versions already kept stay until deleted by you)" aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Suspended
  fi
  restore_cfg() {   # name  get-json-path  put-command-flag  delete-command
    local f="$O/s3-$1.json" cur want; want=$(jq -c "$2" "$f" 2>/dev/null || true)
    cur=$(q aws s3api "get-$1" --bucket "$BUCKET" --output json | jq -c "$2" 2>/dev/null || true)
    [[ "$cur" == "$want" ]] && return 0
    if [[ -z "$want" || "$want" == null ]]; then act "Restore $1: remove (it was not set before)" aws s3api "$4" --bucket "$BUCKET"
    else act "Restore $1 to its recorded value" aws s3api "put-$1" --bucket "$BUCKET" "$3" "$want"; fi
  }
  restore_cfg public-access-block .PublicAccessBlockConfiguration --public-access-block-configuration delete-public-access-block
  restore_cfg bucket-ownership-controls .OwnershipControls --ownership-controls delete-bucket-ownership-controls
  restore_cfg bucket-encryption .ServerSideEncryptionConfiguration --server-side-encryption-configuration delete-bucket-encryption
  # Table: only what Gate A added. Items are not touched.
  if [[ "$(st ttl)" != ENABLED && "$(q aws dynamodb describe-time-to-live --table-name "$TABLE" --query TimeToLiveDescription.TimeToLiveStatus --output text)" == ENABLED ]]; then
    act "Disable TTL (it was off before)" aws dynamodb update-time-to-live --table-name "$TABLE" --time-to-live-specification Enabled=false,AttributeName=expiresAt
  fi
  if [[ "$(st gsi1)" == 0 ]] && aws dynamodb describe-table --table-name "$TABLE" --query 'Table.GlobalSecondaryIndexes[?IndexName==`gsi1`].IndexName' --output text | grep -q gsi1; then
    act "Delete index gsi1 (it did not exist before)" aws dynamodb update-table --table-name "$TABLE" --global-secondary-index-updates '[{"Delete":{"IndexName":"gsi1"}}]'
  fi
  if [[ "$(st trail)" == no ]] && aws cloudtrail get-trail --name "$TRAIL" >/dev/null 2>&1; then
    act "Delete trail $TRAIL (log files already written stay in $LOGBUCKET)" aws cloudtrail delete-trail --name "$TRAIL"
  fi
  if [[ "$(st analyzer)" == no ]] && aws accessanalyzer get-analyzer --analyzer-name "$ANALYZER" >/dev/null 2>&1; then
    act "Delete analyzer $ANALYZER" aws accessanalyzer delete-analyzer --analyzer-name "$ANALYZER"
  fi
  [[ "$(st logbucket)" == no ]] && echo "  Kept on purpose: log bucket $LOGBUCKET (audit evidence). Delete it in the S3 console when no longer needed."
  echo "  Kept on purpose: GuardDuty's validation file 'malware-protection-resource-validation-object' at the bucket root, if present (harmless; delete if wanted)."
  say "Rollback complete — account returned to its recorded pre-Gate A state"
  exit 0
fi

# ======================================================================================== VERIFY
if [[ "$MODE" == verify ]]; then
  say "VERIFY (read-only, plus a 2-file scan test in $TEST_PREFIX that is removed afterwards)"
  FAILS=0; chk() { if eval "$2"; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS=$((FAILS+1)); fi; }
  chk "Public-access block: all 4 on" "[[ \$(q aws s3api get-public-access-block --bucket $BUCKET --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,IgnorePublicAcls,BlockPublicPolicy,RestrictPublicBuckets]' --output text) == 'True	True	True	True' ]]"
  chk "Object ownership: BucketOwnerEnforced (ACLs off)" "[[ \$(q aws s3api get-bucket-ownership-controls --bucket $BUCKET --query 'OwnershipControls.Rules[0].ObjectOwnership' --output text) == BucketOwnerEnforced ]]"
  chk "Default encryption on" "[[ -n \$(q aws s3api get-bucket-encryption --bucket $BUCKET --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text) ]]"
  chk "Versioning Enabled" "[[ \$(q aws s3api get-bucket-versioning --bucket $BUCKET --query Status --output text) == Enabled ]]"
  chk "Bucket not public" "[[ \$(q aws s3api get-bucket-policy-status --bucket $BUCKET --query PolicyStatus.IsPublic --output text) != True ]]"
  chk "Lifecycle: 3 Ricarti rules" "[[ \$(q aws s3api get-bucket-lifecycle-configuration --bucket $BUCKET --query 'length(Rules[?starts_with(ID,\`ricarti-\`)])' --output text) == 3 ]]"
  chk "CORS: Ricarti upload rule" "q aws s3api get-bucket-cors --bucket $BUCKET --output text | grep -q ricarti-website-uploads"
  chk "Bucket policy: TLS-only + download-only-clean" "[[ \$(q aws s3api get-bucket-policy --bucket $BUCKET --query Policy --output text | jq '[.Statement[].Sid|select(startswith(\"Ricarti\"))]|length') == 2 ]]"
  chk "Table TTL on expiresAt" "[[ \$(q aws dynamodb describe-time-to-live --table-name $TABLE --query 'TimeToLiveDescription.[TimeToLiveStatus,AttributeName]' --output text) == 'ENABLED	expiresAt' ]]"
  chk "Table index gsi1 ACTIVE" "[[ \$(aws dynamodb describe-table --table-name $TABLE --query 'Table.GlobalSecondaryIndexes[?IndexName==\`gsi1\`].IndexStatus' --output text) == ACTIVE ]]"
  chk "Point-in-time recovery still on" "[[ \$(aws dynamodb describe-continuous-backups --table-name $TABLE --query ContinuousBackupsDescription.PointInTimeRecoveryDescription.PointInTimeRecoveryStatus --output text) == ENABLED ]]"
  chk "Deletion protection still on" "[[ \$(aws dynamodb describe-table --table-name $TABLE --query Table.DeletionProtectionEnabled --output text) == True ]]"
  chk "Stack $STACK complete" "[[ \$(q aws cloudformation describe-stacks --stack-name $STACK --query 'Stacks[0].StackStatus' --output text) =~ ^(CREATE|UPDATE)_COMPLETE$ ]]"
  chk "Vercel OIDC provider present" "aws iam get-open-id-connect-provider --open-id-connect-provider-arn $OIDC_ARN >/dev/null 2>&1"
  chk "Upload role present" "aws iam get-role --role-name ricarti-website-uploads-preview >/dev/null 2>&1"
  chk "Malware protection plan ACTIVE" "[[ \$(q aws guardduty get-malware-protection-plan --malware-protection-plan-id \$(q aws cloudformation describe-stacks --stack-name $STACK --query 'Stacks[0].Outputs[?OutputKey==\`MalwareProtectionPlanId\`].OutputValue' --output text) --query Status --output text) == ACTIVE ]]"
  chk "Budget $BUDGET present (4 alerts)" "[[ \$(q aws budgets describe-notifications-for-budget --account-id $ACCOUNT --budget-name $BUDGET --query 'length(Notifications)' --output text) == 4 ]]"
  chk "CloudTrail logging (multi-region)" "[[ \$(q aws cloudtrail get-trail-status --name $TRAIL --query IsLogging --output text) == True ]]"
  chk "Access Analyzer ACTIVE" "[[ \$(q aws accessanalyzer get-analyzer --analyzer-name $ANALYZER --query analyzer.status --output text) == ACTIVE ]]"
  say "Malware-scan test (2 tiny files, removed afterwards; scan cost: inside the free 1,000 files / 1 GB)"
  printf 'Ricarti Gate A clean test file\n' >"$WORK/clean.txt"
  printf '%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' >"$WORK/eicar.txt"   # industry-standard harmless test string
  aws s3api put-object --bucket "$BUCKET" --key "${TEST_PREFIX}00-clean.txt" --body "$WORK/clean.txt" >/dev/null
  aws s3api put-object --bucket "$BUCKET" --key "${TEST_PREFIX}01-eicar.txt" --body "$WORK/eicar.txt" >/dev/null
  rm -f "$WORK/eicar.txt"
  tag() { q aws s3api get-object-tagging --bucket "$BUCKET" --key "$1" --query 'TagSet[?Key==`GuardDutyMalwareScanStatus`].Value' --output text; }
  for i in $(seq 1 30); do C=$(tag "${TEST_PREFIX}00-clean.txt"); E=$(tag "${TEST_PREFIX}01-eicar.txt"); [[ -n "$C" && -n "$E" ]] && break; sleep 10; done
  chk "Clean file tagged NO_THREATS_FOUND (got: ${C:-none})" "[[ '$C' == NO_THREATS_FOUND ]]"
  chk "Test virus tagged THREATS_FOUND (got: ${E:-none})" "[[ '$E' == THREATS_FOUND ]]"
  chk "Infected file cannot be downloaded" "! aws s3api get-object --bucket $BUCKET --key ${TEST_PREFIX}01-eicar.txt $WORK/x >/dev/null 2>&1"
  rm -f "$WORK/x"
  aws s3api list-object-versions --bucket "$BUCKET" --prefix "$TEST_PREFIX" --output json \
   | jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}]' | {
     read -r V; if [[ "$V" != "[]" ]]; then aws s3api delete-objects --bucket "$BUCKET" --delete "{\"Objects\":$V,\"Quiet\":true}" >/dev/null; fi; }
  ok "Test files and their versions removed"
  say "Result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && echo "Gate A verified. Send this output to Claude." || echo "Send this output to Claude."
  exit 0
fi

# ======================================================================================== PLAN / APPLY
if [[ "$MODE" == apply ]]; then
  read -r -p "Type APPLY to make the Gate A changes in account $ACCOUNT: " A; [[ "$A" == APPLY ]] || die "Cancelled"
fi

# ---------------------------------------------------------------------- conflicts that would make apply unsafe
say "Conflict checks"
EXISTING_PLAN=$(q aws guardduty list-malware-protection-plans --query 'MalwareProtectionPlans[].MalwareProtectionPlanId' --output text)
STACK_STATUS=$(q aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text)
if [[ -n "$EXISTING_PLAN" && -z "$STACK_STATUS" ]]; then
  for p in $EXISTING_PLAN; do
    [[ "$(q aws guardduty get-malware-protection-plan --malware-protection-plan-id "$p" --query ProtectedResource.S3Bucket.BucketName --output text)" == "$BUCKET" ]] && die "A malware protection plan ($p) already protects this bucket outside the stack. Claude will adapt the stack to reuse it."
  done
fi
for r in ricarti-website-uploads-preview ricarti-guardduty-s3-malware-scan; do
  if aws iam get-role --role-name "$r" >/dev/null 2>&1 && [[ -z "$STACK_STATUS" ]]; then die "Role $r already exists outside the stack"; fi
done
CREATE_OIDC=true; OIDC_PARAM=""
if aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN" >/dev/null 2>&1; then
  OWNER=$(q aws cloudformation describe-stack-resources --stack-name "$STACK" --logical-resource-id VercelOidcProvider --query 'StackResources[0].PhysicalResourceId' --output text)
  if [[ "$OWNER" != "$OIDC_ARN" ]]; then CREATE_OIDC=false; OIDC_PARAM="$OIDC_ARN"; ok "Vercel OIDC provider already exists: reused"; fi
fi
CREATE_BUDGET=true
if aws budgets describe-budget --account-id "$ACCOUNT" --budget-name "$BUDGET" >/dev/null 2>&1; then
  INSTACK=$(q aws cloudformation describe-stack-resources --stack-name "$STACK" --logical-resource-id MonthlyBudget --query 'StackResources[0].PhysicalResourceId' --output text)
  [[ -z "$INSTACK" ]] && { CREATE_BUDGET=false; ok "Budget $BUDGET already exists outside the stack: kept as is (check its alerts in verify)"; }
fi
OTHER_BUDGETS=$(q aws budgets describe-budgets --account-id "$ACCOUNT" --query 'Budgets[].BudgetName' --output text)
[[ -n "$OTHER_BUDGETS" ]] && ok "Existing budgets: $OTHER_BUDGETS"
ok "No blocking conflict"

# ---------------------------------------------------------------------- A-2 (part 1) bucket hardening
say "A-2 Harden the existing bucket (no object is touched)"
PAB=$(q aws s3api get-public-access-block --bucket "$BUCKET" --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,IgnorePublicAcls,BlockPublicPolicy,RestrictPublicBuckets]' --output text)
[[ "$PAB" == $'True\tTrue\tTrue\tTrue' ]] && ok "Public-access block: all 4 on" || {
  [[ "$(q aws s3api get-bucket-policy-status --bucket "$BUCKET" --query PolicyStatus.IsPublic --output text)" == True ]] && warn "Bucket is PUBLIC now; this step makes it private"
  act "Turn on all 4 public-access block settings" aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true; }
[[ "$(q aws s3api get-bucket-ownership-controls --bucket "$BUCKET" --query 'OwnershipControls.Rules[0].ObjectOwnership' --output text)" == BucketOwnerEnforced ]] && ok "ACLs disabled (BucketOwnerEnforced)" || \
  act "Disable ACLs (BucketOwnerEnforced)" aws s3api put-bucket-ownership-controls --bucket "$BUCKET" --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerEnforced}]'
ENC=$(q aws s3api get-bucket-encryption --bucket "$BUCKET" --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text)
[[ -n "$ENC" ]] && ok "Default encryption on ($ENC): kept" || \
  act "Turn on default encryption (SSE-S3, no cost)" aws s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'
[[ "$(q aws s3api get-bucket-versioning --bucket "$BUCKET" --query Status --output text)" == Enabled ]] && ok "Versioning on" || \
  act "Turn on versioning (deleted or overwritten files recoverable; old versions in pending/ expire after 30 days)" aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
CUR_LC=$(q aws s3api get-bucket-lifecycle-configuration --bucket "$BUCKET" --output json); CUR_LC=${CUR_LC:-'{"Rules":[]}'}
NEW_LC=$(jq -c --argjson ours "$OUR_LIFECYCLE" '{Rules: ((.Rules | map(select((.ID // "") | startswith("ricarti-") | not))) + $ours)}' <<<"$CUR_LC")
[[ "$(jq -S '.Rules|sort_by(.ID)' <<<"$NEW_LC")" == "$(jq -S '.Rules|sort_by(.ID)' <<<"$CUR_LC")" ]] && ok "Lifecycle rules in place" || \
  act "Lifecycle: add 3 Ricarti rules, keep $(jq '[.Rules[]|select((.ID // "")|startswith("ricarti-")|not)]|length' <<<"$CUR_LC") existing rule(s)" aws s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration "$NEW_LC"
CUR_CORS=$(q aws s3api get-bucket-cors --bucket "$BUCKET" --output json); CUR_CORS=${CUR_CORS:-'{"CORSRules":[]}'}
NEW_CORS=$(jq -c --argjson ours "$OUR_CORS" '{CORSRules: ((.CORSRules | map(select((.ID // "") != "ricarti-website-uploads"))) + $ours)}' <<<"$CUR_CORS")
[[ "$(jq -S . <<<"$NEW_CORS")" == "$(jq -S . <<<"$CUR_CORS")" ]] && ok "CORS rule in place" || \
  act "CORS: browser uploads (PUT) only from ricartidrywall.ca and this project's Preview addresses" aws s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "$NEW_CORS"

# ---------------------------------------------------------------------- A-3 table
say "A-3 Existing table: TTL and email-retry index (no item is read or changed)"
TTL=$(q aws dynamodb describe-time-to-live --table-name "$TABLE" --query 'TimeToLiveDescription.[TimeToLiveStatus,AttributeName]' --output text)
case "$TTL" in
  ENABLED*expiresAt|ENABLING*expiresAt) ok "TTL on expiresAt";;
  ENABLED*|ENABLING*) die "TTL is already on a different attribute ($TTL); Claude will adapt the code instead";;
  *) act "Enable TTL on expiresAt (unsent drafts expire; submitted enquiries have no expiresAt and are kept)" aws dynamodb update-time-to-live --table-name "$TABLE" --time-to-live-specification Enabled=true,AttributeName=expiresAt;;
esac
if aws dynamodb describe-table --table-name "$TABLE" --query 'Table.GlobalSecondaryIndexes[?IndexName==`gsi1`].IndexName' --output text | grep -q gsi1; then ok "Index gsi1 exists"
else
  act "Create index gsi1 (gsi1pk/gsi1sk, on-demand) for the email-retry list" aws dynamodb update-table --table-name "$TABLE" \
    --attribute-definitions AttributeName=gsi1pk,AttributeType=S AttributeName=gsi1sk,AttributeType=S \
    --global-secondary-index-updates '[{"Create":{"IndexName":"gsi1","KeySchema":[{"AttributeName":"gsi1pk","KeyType":"HASH"},{"AttributeName":"gsi1sk","KeyType":"RANGE"}],"Projection":{"ProjectionType":"ALL"}}}]'
  if [[ "$MODE" == apply ]]; then
    for i in $(seq 1 60); do S=$(aws dynamodb describe-table --table-name "$TABLE" --query 'Table.GlobalSecondaryIndexes[?IndexName==`gsi1`].IndexStatus' --output text); [[ "$S" == ACTIVE ]] && break; sleep 10; done
    [[ "$S" == ACTIVE ]] && ok "gsi1 ACTIVE" || warn "gsi1 still $S; verify will re-check"
  fi
fi

# ---------------------------------------------------------------------- A-4 / A-5 stack
say "A-4/A-5 Stack $STACK: Vercel OIDC + upload role + malware scanning + budget"
mkdir -p "$WORK"; TEMPLATE="$WORK/website-uploads.yaml"
cat >"$TEMPLATE" <<'RICARTI_TEMPLATE'
# Ricarti Drywall — website uploads infrastructure (Task 010-A / 010-B), ca-central-1.
# REUSES the existing private S3 bucket and DynamoDB table (passed as parameters); it creates only what is missing:
#   - Vercel OIDC identity provider (optional, if not already present) and one least-privilege role per environment
#   - GuardDuty Malware Protection plan for the bucket's pending/ prefix (+ its service role)
#   - AWS Budget with e-mail notifications at USD 5, 10 and 20
# No access keys are created. Deploy only after CEO approval (Gate A), first for Preview.
AWSTemplateFormatVersion: '2010-09-09'
Description: Ricarti website uploads - OIDC role, malware scanning, budget alerts (reuses existing bucket and table)

Parameters:
  BucketName:
    Type: String
    Description: Existing private bucket
  TableName:
    Type: String
    Description: Existing DynamoDB table
  VercelTeamSlug:
    Type: String
    Default: ricarti
    AllowedValues: [ricarti]
    Description: Vercel team slug used in the OIDC issuer (https://oidc.vercel.com/<slug>); also written in the trust policy
  VercelProjectName:
    Type: String
    Default: ricarti-drywall-website
  VercelEnvironment:
    Type: String
    AllowedValues: [preview, production]
    Default: preview
  CreateOidcProvider:
    Type: String
    AllowedValues: ['true', 'false']
    Default: 'true'
  ExistingOidcProviderArn:
    Type: String
    Default: ''
    Description: Used when CreateOidcProvider is false
  BudgetEmail:
    Type: String
    Default: cris@ricartidrywall.ca
  CreateBudget:
    Type: String
    AllowedValues: ['true', 'false']
    Default: 'true'
    Description: false when the account budget already exists (one budget per account, not per environment)

Conditions:
  MakeOidc: !Equals [!Ref CreateOidcProvider, 'true']
  MakeBudget: !Equals [!Ref CreateBudget, 'true']

Resources:
  VercelOidcProvider:
    Type: AWS::IAM::OIDCProvider
    Condition: MakeOidc
    Properties:
      Url: !Sub https://oidc.vercel.com/${VercelTeamSlug}
      ClientIdList: [!Sub 'https://vercel.com/${VercelTeamSlug}']

  WebsiteUploadsRole:
    Type: AWS::IAM::Role
    Properties:
      RoleName: !Sub ricarti-website-uploads-${VercelEnvironment}
      MaxSessionDuration: 3600
      AssumeRolePolicyDocument:
        Version: '2012-10-17'
        Statement:
          - Effect: Allow
            Principal:
              Federated: !If [MakeOidc, !Ref VercelOidcProvider, !Ref ExistingOidcProviderArn]
            Action: sts:AssumeRoleWithWebIdentity
            Condition:
              # Condition keys cannot be built with !Sub, so the team slug is written here. Confirm "ricarti" at the audit
              # (preview hosts end in -ricarti.vercel.app) and keep VercelTeamSlug equal to it.
              StringEquals:
                'oidc.vercel.com/ricarti:aud': 'https://vercel.com/ricarti'
              StringLike:
                'oidc.vercel.com/ricarti:sub': !Sub 'owner:ricarti:project:${VercelProjectName}:environment:${VercelEnvironment}'
      Policies:
        - PolicyName: uploads-least-privilege
          PolicyDocument:
            Version: '2012-10-17'
            Statement:
              - Sid: UploadAndCheckPendingFiles
                Effect: Allow
                Action: [s3:PutObject, s3:GetObject, s3:DeleteObject, s3:PutObjectTagging, s3:AbortMultipartUpload, s3:ListMultipartUploadParts]
                Resource: !Sub arn:aws:s3:::${BucketName}/pending/*
              - Sid: EnquiryRecords
                Effect: Allow
                Action: [dynamodb:GetItem, dynamodb:PutItem, dynamodb:UpdateItem, dynamodb:Query, dynamodb:BatchGetItem]
                Resource:
                  - !Sub arn:aws:dynamodb:${AWS::Region}:${AWS::AccountId}:table/${TableName}
                  - !Sub arn:aws:dynamodb:${AWS::Region}:${AWS::AccountId}:table/${TableName}/index/gsi1

  MalwareScanRole:
    Type: AWS::IAM::Role
    Properties:
      RoleName: ricarti-guardduty-s3-malware-scan
      AssumeRolePolicyDocument:
        Version: '2012-10-17'
        Statement:
          - Effect: Allow
            Principal: { Service: malware-protection-plan.guardduty.amazonaws.com }
            Action: sts:AssumeRole
      Policies:
        - PolicyName: scan-pending-prefix
          PolicyDocument:
            Version: '2012-10-17'
            Statement:
              - Effect: Allow
                Action: [events:PutRule, events:DeleteRule, events:PutTargets, events:RemoveTargets]
                Resource: !Sub arn:aws:events:${AWS::Region}:${AWS::AccountId}:rule/DO-NOT-DELETE-AmazonGuardDutyMalwareProtectionS3*
                Condition: { StringLike: { 'events:ManagedBy': malware-protection-plan.guardduty.amazonaws.com } }
              - Effect: Allow
                Action: [events:DescribeRule, events:ListTargetsByRule]
                Resource: !Sub arn:aws:events:${AWS::Region}:${AWS::AccountId}:rule/DO-NOT-DELETE-AmazonGuardDutyMalwareProtectionS3*
              - Effect: Allow
                Action: [s3:PutBucketNotification, s3:GetBucketNotification, s3:GetBucketLocation, s3:ListBucket]
                Resource: !Sub arn:aws:s3:::${BucketName}
              - Effect: Allow
                Action: [s3:GetObject, s3:GetObjectVersion, s3:GetObjectTagging, s3:GetObjectVersionTagging, s3:PutObjectTagging, s3:PutObjectVersionTagging]
                Resource: !Sub arn:aws:s3:::${BucketName}/pending/*
              - Effect: Allow
                Action: [s3:PutObject]
                Resource: !Sub arn:aws:s3:::${BucketName}/malware-protection-resource-validation-object

  MalwareProtectionPlan:
    Type: AWS::GuardDuty::MalwareProtectionPlan
    Properties:
      Role: !GetAtt MalwareScanRole.Arn
      ProtectedResource:
        S3Bucket:
          BucketName: !Ref BucketName
          ObjectPrefixes: [pending/]
      Actions:
        Tagging: { Status: ENABLED }    # adds GuardDutyMalwareScanStatus to every scanned object

  MonthlyBudget:
    Type: AWS::Budgets::Budget
    Condition: MakeBudget
    Properties:
      Budget:
        BudgetName: ricarti-aws-monthly
        BudgetType: COST
        TimeUnit: MONTHLY
        BudgetLimit: { Amount: 20, Unit: USD }
        CostTypes: { IncludeCredit: false, IncludeRefund: false }   # alert on real usage even while free-plan credits pay the bill
      NotificationsWithSubscribers:
        - Notification: { NotificationType: ACTUAL, ComparisonOperator: GREATER_THAN, Threshold: 5, ThresholdType: ABSOLUTE_VALUE }
          Subscribers: [{ SubscriptionType: EMAIL, Address: !Ref BudgetEmail }]
        - Notification: { NotificationType: ACTUAL, ComparisonOperator: GREATER_THAN, Threshold: 10, ThresholdType: ABSOLUTE_VALUE }
          Subscribers: [{ SubscriptionType: EMAIL, Address: !Ref BudgetEmail }]
        - Notification: { NotificationType: ACTUAL, ComparisonOperator: GREATER_THAN, Threshold: 20, ThresholdType: ABSOLUTE_VALUE }
          Subscribers: [{ SubscriptionType: EMAIL, Address: !Ref BudgetEmail }]
        - Notification: { NotificationType: FORECASTED, ComparisonOperator: GREATER_THAN, Threshold: 20, ThresholdType: ABSOLUTE_VALUE }
          Subscribers: [{ SubscriptionType: EMAIL, Address: !Ref BudgetEmail }]

Outputs:
  UploadsRoleArn:
    Description: Value for the Vercel environment variable AWS_ROLE_ARN
    Value: !GetAtt WebsiteUploadsRole.Arn
  MalwareScanRoleArn:
    Description: Role GuardDuty uses to scan pending/ (exempt from the download-only-when-clean rule)
    Value: !GetAtt MalwareScanRole.Arn
  MalwareProtectionPlanId:
    Value: !Ref MalwareProtectionPlan
RICARTI_TEMPLATE
aws cloudformation validate-template --template-body "file://$TEMPLATE" >/dev/null && ok "Template valid"
if [[ "$STACK_STATUS" == ROLLBACK_COMPLETE ]]; then act "Remove failed first attempt of the stack (it created nothing)" aws cloudformation delete-stack --stack-name "$STACK"; [[ "$MODE" == apply ]] && aws cloudformation wait stack-delete-complete --stack-name "$STACK"; fi
PARAMS=(BucketName="$BUCKET" TableName="$TABLE" VercelTeamSlug="$TEAM" VercelProjectName="$PROJECT" VercelEnvironment=preview
        CreateOidcProvider="$CREATE_OIDC" ExistingOidcProviderArn="$OIDC_PARAM" CreateBudget="$CREATE_BUDGET" BudgetEmail=cris@ricartidrywall.ca)
if [[ "$MODE" == apply ]]; then
  todo "Create/update stack (2-5 minutes)"
  aws cloudformation deploy --stack-name "$STACK" --template-file "$TEMPLATE" --capabilities CAPABILITY_NAMED_IAM \
    --no-fail-on-empty-changeset --parameter-overrides "${PARAMS[@]}" --tags "${TAGS[@]}" \
    || { aws cloudformation describe-stack-events --stack-name "$STACK" --query 'StackEvents[?contains(ResourceStatus,`FAILED`)].[LogicalResourceId,ResourceStatusReason]' --output text | head -5; die "Stack failed (AWS rolled it back automatically; nothing left half-made)"; }
  ok "Stack $(aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text)"
else todo "WOULD: create/update stack with: ${PARAMS[*]}"; fi

# ---------------------------------------------------------------------- A-2 (part 2) bucket policy
say "A-2 Bucket policy: TLS only; files in pending/ downloadable only when scanned clean"
CUR_POL=$(q aws s3api get-bucket-policy --bucket "$BUCKET" --query Policy --output text); CUR_POL=${CUR_POL:-'{"Version":"2012-10-17","Statement":[]}'}
NEW_POL=$(jq -c --argjson ours "$OUR_POLICY" '.Version="2012-10-17" | .Statement = ((.Statement | map(select((.Sid // "") | startswith("Ricarti") | not))) + $ours)' <<<"$CUR_POL")
[[ "$(jq -S .Statement <<<"$NEW_POL")" == "$(jq -S .Statement <<<"$CUR_POL")" ]] && ok "Bucket policy in place" || \
  act "Bucket policy: add 2 Ricarti deny statements, keep $(jq '[.Statement[]|select((.Sid // "")|startswith("Ricarti")|not)]|length' <<<"$CUR_POL") existing statement(s)" aws s3api put-bucket-policy --bucket "$BUCKET" --policy "$NEW_POL"

# ---------------------------------------------------------------------- A-6 CloudTrail + Access Analyzer
say "A-6 Audit trail (management events only, 1 copy = free) and Access Analyzer (free)"
OTHER_TRAIL=$(q aws cloudtrail describe-trails --query "trailList[?IsMultiRegionTrail && Name!='$TRAIL'].Name" --output text)
if [[ -n "$OTHER_TRAIL" ]]; then ok "A multi-region trail already exists ($OTHER_TRAIL): reused, no second paid copy created"
else
  if aws s3api head-bucket --bucket "$LOGBUCKET" >/dev/null 2>&1; then ok "Log bucket exists"
  else
    act "Create private log bucket $LOGBUCKET" aws s3api create-bucket --bucket "$LOGBUCKET" --create-bucket-configuration LocationConstraint="$REGION"
    act "Log bucket: block public access" aws s3api put-public-access-block --bucket "$LOGBUCKET" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
    act "Log bucket: encryption" aws s3api put-bucket-encryption --bucket "$LOGBUCKET" --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'
    act "Log bucket: delete logs after 365 days" aws s3api put-bucket-lifecycle-configuration --bucket "$LOGBUCKET" --lifecycle-configuration '{"Rules":[{"ID":"ricarti-logs-365-days","Status":"Enabled","Filter":{"Prefix":""},"Expiration":{"Days":365},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]}'
    act "Log bucket: tags" aws s3api put-bucket-tagging --bucket "$LOGBUCKET" --tagging 'TagSet=[{Key=Company,Value=RicartiDrywall},{Key=Project,Value=DigitalTransformation},{Key=DataClassification,Value=Confidential}]'
  fi
  TRAIL_ARN="arn:aws:cloudtrail:${REGION}:${ACCOUNT}:trail/${TRAIL}"
  LOGPOL=$(jq -nc --arg b "$LOGBUCKET" --arg a "$ACCOUNT" --arg t "$TRAIL_ARN" '{Version:"2012-10-17",Statement:[
    {Sid:"CloudTrailAclCheck",Effect:"Allow",Principal:{Service:"cloudtrail.amazonaws.com"},Action:"s3:GetBucketAcl",Resource:"arn:aws:s3:::\($b)",Condition:{StringEquals:{"aws:SourceArn":$t}}},
    {Sid:"CloudTrailWrite",Effect:"Allow",Principal:{Service:"cloudtrail.amazonaws.com"},Action:"s3:PutObject",Resource:"arn:aws:s3:::\($b)/AWSLogs/\($a)/*",Condition:{StringEquals:{"aws:SourceArn":$t,"s3:x-amz-acl":"bucket-owner-full-control"}}},
    {Sid:"RicartiDenyInsecureTransport",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:["arn:aws:s3:::\($b)","arn:aws:s3:::\($b)/*"],Condition:{Bool:{"aws:SecureTransport":"false"}}}]}')
  [[ "$(q aws s3api get-bucket-policy --bucket "$LOGBUCKET" --query Policy --output text | jq -S . 2>/dev/null)" == "$(jq -S . <<<"$LOGPOL")" ]] && ok "Log bucket policy in place" || \
    act "Log bucket policy: only this trail may write" aws s3api put-bucket-policy --bucket "$LOGBUCKET" --policy "$LOGPOL"
  if aws cloudtrail get-trail --name "$TRAIL" >/dev/null 2>&1; then ok "Trail $TRAIL exists"
  else act "Create multi-region trail $TRAIL (management events, log-file validation)" aws cloudtrail create-trail --name "$TRAIL" --s3-bucket-name "$LOGBUCKET" \
         --is-multi-region-trail --include-global-service-events --enable-log-file-validation --tags-list Key=Company,Value=RicartiDrywall Key=Project,Value=DigitalTransformation; fi
  [[ "$(q aws cloudtrail get-trail-status --name "$TRAIL" --query IsLogging --output text)" == True ]] && ok "Trail logging" || act "Start logging" aws cloudtrail start-logging --name "$TRAIL"
fi
EXIST_AN=$(q aws accessanalyzer list-analyzers --type ACCOUNT --query 'analyzers[?status==`ACTIVE`].name' --output text)
[[ -n "$EXIST_AN" ]] && ok "Access Analyzer exists ($EXIST_AN)" || \
  act "Create IAM Access Analyzer (external access, free)" aws accessanalyzer create-analyzer --analyzer-name "$ANALYZER" --type ACCOUNT --tags Company=RicartiDrywall,Project=DigitalTransformation

# ---------------------------------------------------------------------- A-7 values for Vercel
say "A-7 Values for Vercel (Preview, branch preview/task-010-storage-uploads only)"
ROLE_OUT=$(q aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].Outputs[?OutputKey==`UploadsRoleArn`].OutputValue' --output text)
cat <<EOF
  Plain settings (Claude can enter these through the Vercel connector once you approve):
    RD_UPLOADS_ENABLED = true
    RD_S3_BUCKET       = $BUCKET
    RD_DDB_TABLE       = $TABLE
    RD_DDB_KEY         = enquiryId
    RD_AWS_REGION      = $REGION
    AWS_ROLE_ARN       = ${ROLE_OUT:-$UPLOAD_ROLE_ARN}
EOF
if [[ "$MODE" == apply ]]; then
  echo "  Secrets for YOU to paste into Vercel as Sensitive (shown once, not saved anywhere; do not send them to anyone):"
  echo "    RD_UPLOAD_SESSION_SECRET = $(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"
  echo "    CRON_SECRET              = $(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"
fi

say "Estimated monthly cost (USD, before 13% HST; 1 USD = 1.44 CAD)"
cat <<'EOF'
  Preview (testing only) ....................................... under USD 0.50 / CAD 0.72
  Production, low volume  (40 enquiries/month with files) ...... about USD 1-3   / CAD 1.44-4.32 in year 1
  Production, high volume (150 enquiries/month with files) ..... about USD 4-12  / CAD 5.76-17.28 in year 1
    Storage USD 0.025/GB-month; malware scan USD 0.09/GB + USD 0.215 per 1,000 files after free 1 GB / 1,000 files;
    CloudTrail first trail, Access Analyzer, Budgets, IAM role and OIDC: no charge; table well inside the free 25 GB.
  Budget alerts (email to cris@ricartidrywall.ca) at USD 5, 10, 20 actual and 20 forecast. They are WARNINGS, not limits.
  Emergency stop: set RD_UPLOADS_ENABLED=false in Vercel and redeploy.
EOF

if [[ "$MODE" == plan ]]; then say "PLAN finished — nothing was changed. Review, then run:  bash ricarti-gate-a.sh apply"
else say "APPLY finished. Next: bash ricarti-gate-a.sh verify   (then send the output to Claude)"
  echo "  Also confirm the AWS budget email subscription if AWS sends one, and in Vercel: Project ricarti-drywall-website"
  echo "  -> Settings -> Security -> Secure Backend Access with OIDC Federation: Enabled, Issuer Mode: Team."
  echo "  Backup of the previous settings: $BACKUP"; fi
