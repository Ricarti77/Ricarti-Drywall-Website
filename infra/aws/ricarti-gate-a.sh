#!/usr/bin/env bash
# =====================================================================================================
#  RICARTI DRYWALL — GATE A: isolated Preview for website document uploads            (script v2)
#  Run in AWS CloudShell, Canada (Central) ca-central-1, signed in with AdministratorAccess.
#
#    bash ricarti-gate-a.sh plan        read-only: shows what exists and what WOULD change (default)
#    bash ricarti-gate-a.sh apply       makes the Gate A changes; asks you to type APPLY
#    bash ricarti-gate-a.sh verify      read-only checks + IAM policy simulation; exit code 1 if anything fails
#    bash ricarti-gate-a.sh scan-test   ACTIVE test: 2 tiny files in a unique test folder, removed afterwards
#    bash ricarti-gate-a.sh secrets     creates the 2 Preview app secrets ONCE in a private file (never printed)
#    bash ricarti-gate-a.sh rollback    undoes exactly what apply recorded; asks you to type ROLLBACK
#
#  Fail closed: any AWS error other than "not found" (AccessDenied, throttling, unknown) stops the script.
#  Every change apply makes is written to ~/ricarti-gate-a/journal.jsonl with the exact value before and after.
#  Rollback reverses only those changes, and only where the setting still holds the value apply wrote;
#  anything changed since by someone else is kept and listed for review.
#  Scope: Preview only. Everything is limited to the bucket folder preview/ and the Preview Vercel environment.
#  No customer file or table record is read, changed or deleted. Production, DNS and Microsoft 365 are not touched.
# =====================================================================================================
set -Eeuo pipefail
shopt -s inherit_errexit
MODE="${1:-plan}"
export AWS_DEFAULT_REGION=ca-central-1 AWS_REGION=ca-central-1 AWS_PAGER=""
REGION=ca-central-1
ACCOUNT=137806983223
BUCKET=ricarti-private-documents-137806983223-ca-central-1-an
TABLE=ricarti-enquiries-preview
PREFIX=preview                                  # Preview folder; production will use pending/ with its own role (Gate B)
STACK=ricarti-website-uploads-preview
TRAIL=ricarti-management-trail
LOGBUCKET=ricarti-cloudtrail-logs-137806983223-ca-central-1
ANALYZER=ricarti-external-access
BUDGET=ricarti-aws-monthly
TEAM=ricarti
PROJECT=ricarti-drywall-website
OIDC_HOST="oidc.vercel.com/${TEAM}"
OIDC_ARN="arn:aws:iam::${ACCOUNT}:oidc-provider/${OIDC_HOST}"
EXPECT_AUD="https://vercel.com/${TEAM}"
EXPECT_SUB="owner:${TEAM}:project:${PROJECT}:environment:preview"
UPLOAD_ROLE=ricarti-website-uploads-preview
SCAN_ROLE=ricarti-guardduty-s3-malware-scan
UPLOAD_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/${UPLOAD_ROLE}"
SCAN_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/${SCAN_ROLE}"
TAGS=(Company=RicartiDrywall Project=DigitalTransformation Environment=Preview)
WORK="$HOME/ricarti-gate-a"; JOURNAL="$WORK/journal.jsonl"; STAMP="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$WORK"; chmod 700 "$WORK"
ERRF="$(mktemp)"; trap 'rm -f "$ERRF"' EXIT

B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
say()  { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s[ok]%s %s\n' "$G" "$N" "$*"; }
todo() { printf '  %s[change]%s %s\n' "$Y" "$N" "$*"; }
warn() { printf '  %s[review]%s %s\n' "$Y" "$N" "$*"; }
die()  { printf '\n%s[STOPPED]%s %s\nNothing further was changed. Send this output to Claude.\n' "$R" "$N" "$*" >&2; exit 1; }
trap 'printf "\n%s[STOPPED]%s line %s: %s\nNothing after this step ran. Send this output to Claude.\n" "$R" "$N" "$LINENO" "$BASH_COMMAND" >&2' ERR

# rd ABSENT_CODES aws-args...   Read. Prints JSON. "Not found" codes listed in ABSENT_CODES (regex) -> prints nothing.
# Any other failure (AccessDenied, throttling, network, unknown) -> stops the whole script (fail closed).
rd() {
  local absent="$1"; shift; local out code
  if out=$(aws "$@" --output json 2>"$ERRF"); then printf '%s' "$out"; return 0; fi
  code=$(sed -nE 's/.*An error occurred \(([^)]+)\).*/\1/p' "$ERRF" | head -1)
  if [[ -n "$absent" && -n "$code" && "$code" =~ ^($absent)$ ]]; then return 0; fi
  printf '\n%s[STOPPED]%s AWS read failed (%s): aws %s\n  %s\n' "$R" "$N" "${code:-no error code}" "$*" "$(head -c 400 "$ERRF")" >&2
  exit 2
}
# wr aws-args...   Write. Any failure stops the script; nothing is retried silently.
wr() {
  if aws "$@" --output json >/dev/null 2>"$ERRF"; then return 0; fi
  printf '\n%s[STOPPED]%s AWS change failed: aws %s\n  %s\n' "$R" "$N" "$*" "$(head -c 400 "$ERRF")" >&2
  exit 3
}
canon() { jq -cS . 2>/dev/null <<<"${1:-null}" || echo null; }
# journal KIND TARGET BEFORE_JSON AFTER_JSON   (only called after a change succeeded)
journal() {
  jq -nc --arg k "$1" --arg t "$2" --argjson b "${3:-null}" --argjson a "${4:-null}" --arg at "$(date -u +%FT%TZ)" \
     '{at:$at, kind:$k, target:$t, before:$b, after:$a}' >>"$JOURNAL"
}
# change DESCRIPTION KIND TARGET BEFORE AFTER -- aws-args...   plan: prints; apply: changes, then records
change() {
  local d="$1" k="$2" t="$3" b="$4" a="$5"; shift 5; [[ "$1" == -- ]] && shift
  if [[ "$MODE" == apply ]]; then todo "$d"; wr "$@"; journal "$k" "$t" "$b" "$a"; ok "done (recorded)"
  else todo "WOULD: $d"; fi
}

case "$MODE" in plan|apply|verify|scan-test|secrets|rollback) ;; *) die "Use: plan | apply | verify | scan-test | secrets | rollback";; esac
command -v jq >/dev/null || die "jq missing (it is preinstalled in CloudShell)"

# ================================================================================================ SECRETS
if [[ "$MODE" == secrets ]]; then
  SDIR="$WORK/secrets"; SFILE="$SDIR/vercel-preview.env"
  if [[ -f "$SFILE" ]]; then
    ok "Secrets already exist (created $(date -r "$SFILE" '+%F %T')). NOT regenerated."
  else
    mkdir -p "$SDIR"; chmod 700 "$SDIR"; umask 077
    { echo "# Paste into Vercel > ricarti-drywall-website > Settings > Environment Variables"
      echo "# Environment: Preview, branch preview/task-010-storage-uploads, type: Sensitive."
      echo "# Only if these names do NOT already exist there. Never send these values to anyone, including Claude."
      echo "RD_UPLOAD_SESSION_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"
      echo "CRON_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"; } >"$SFILE"
    chmod 600 "$SFILE"; ok "Created once: $SFILE (readable only by you)"
  fi
  echo "  View privately with:   cat $SFILE"
  echo "  After pasting into Vercel, delete it with:   shred -u $SFILE"
  exit 0
fi

# ============================================================================================== PREFLIGHT
say "Preflight (read-only)"
ID=$(rd '' sts get-caller-identity)
[[ "$(jq -r .Account <<<"$ID")" == "$ACCOUNT" ]] || die "Wrong account: $(jq -r .Account <<<"$ID")"
ARN=$(jq -r .Arn <<<"$ID"); ok "Account $ACCOUNT"
if [[ "$ARN" != *AWSReservedSSO_AdministratorAccess* ]]; then
  [[ "$MODE" == plan || "$MODE" == verify ]] && warn "Signed in as $ARN: plan/verify may stop where read access is missing" \
    || die "apply, scan-test and rollback need the AdministratorAccess role (now: $ARN)"
fi
LOC=$(rd 'NoSuchBucket' s3api get-bucket-location --bucket "$BUCKET")
[[ -n "$LOC" ]] || die "Bucket $BUCKET not found"
[[ "$(jq -r '.LocationConstraint // empty' <<<"$LOC")" == "$REGION" ]] || die "Bucket is not in $REGION"
ok "Bucket exists in $REGION (its contents are not listed or read)"
TDESC=$(rd 'ResourceNotFoundException' dynamodb describe-table --table-name "$TABLE")
[[ -n "$TDESC" ]] || die "Table $TABLE not found"
[[ "$(jq -r '.Table.KeySchema|map(.AttributeName+":"+.KeyType)|join(",")' <<<"$TDESC")" == "enquiryId:HASH" ]] || die "Table key is not enquiryId (HASH only)"
ok "Table $TABLE: $(jq -r .Table.TableStatus <<<"$TDESC"), key enquiryId"

# Current state (all reads fail closed) -----------------------------------------------------------------
PAB=$(rd 'NoSuchPublicAccessBlockConfiguration' s3api get-public-access-block --bucket "$BUCKET")
OWN=$(rd 'OwnershipControlsNotFoundError' s3api get-bucket-ownership-controls --bucket "$BUCKET")
ENC=$(rd 'ServerSideEncryptionConfigurationNotFoundError' s3api get-bucket-encryption --bucket "$BUCKET")
VER=$(rd '' s3api get-bucket-versioning --bucket "$BUCKET")
LC=$(rd 'NoSuchLifecycleConfiguration' s3api get-bucket-lifecycle-configuration --bucket "$BUCKET")
CORS=$(rd 'NoSuchCORSConfiguration' s3api get-bucket-cors --bucket "$BUCKET")
POLRAW=$(rd 'NoSuchBucketPolicy' s3api get-bucket-policy --bucket "$BUCKET")
NOTIF=$(rd '' s3api get-bucket-notification-configuration --bucket "$BUCKET")
TTL=$(rd 'ResourceNotFoundException' dynamodb describe-time-to-live --table-name "$TABLE")
STACKD=$(rd 'ValidationError' cloudformation describe-stacks --stack-name "$STACK")
OIDC=$(rd 'NoSuchEntity' iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN")
ROLE_U=$(rd 'NoSuchEntity' iam get-role --role-name "$UPLOAD_ROLE")
ROLE_S=$(rd 'NoSuchEntity' iam get-role --role-name "$SCAN_ROLE")
BUDG=$(rd 'NotFoundException' budgets describe-budget --account-id "$ACCOUNT" --budget-name "$BUDGET")
PLANS=$(rd '' guardduty list-malware-protection-plans)
TRAILS=$(rd '' cloudtrail describe-trails --include-shadow-trails)
ANALYZERS=$(rd '' accessanalyzer list-analyzers --type ACCOUNT)
LOGLOC=$(rd 'NoSuchBucket' s3api get-bucket-location --bucket "$LOGBUCKET")
# Normalized views (absent -> null / empty list)
P_NOW=$(jq -c '.PublicAccessBlockConfiguration // null' <<<"${PAB:-null}")
O_NOW=$(jq -c '.OwnershipControls // null' <<<"${OWN:-null}")
E_NOW=$(jq -c '.ServerSideEncryptionConfiguration // null' <<<"${ENC:-null}")
ENC_ALG=$(jq -r '.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm // empty' <<<"$E_NOW")
V_NOW=$(jq -c '{Status: (.Status // "")}' <<<"${VER:-null}")
L_NOW=$(jq -c '{Rules: (.Rules // [])}' <<<"${LC:-null}")
C_NOW=$(jq -c '{CORSRules: (.CORSRules // [])}' <<<"${CORS:-null}")
if [[ -n "$POLRAW" ]]; then POL_NOW=$(jq -r .Policy <<<"$POLRAW" | jq -c .); POL_BEFORE="$POL_NOW"
else POL_NOW='{"Version":"2012-10-17","Statement":[]}'; POL_BEFORE=null; fi
NOTIF_NOW=$(jq -c '. // {}' <<<"${NOTIF:-null}")
TTL_NOW=$(jq -r 'if . == null then "ABSENT" else .TimeToLiveDescription | "\(.TimeToLiveStatus) \(.AttributeName // "")" end' <<<"${TTL:-null}")
GSI_NOW=$(jq -c '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | {k:[.KeySchema[]|.AttributeName+":"+.KeyType], p:.Projection.ProjectionType}]' <<<"$TDESC")
STACK_STATUS=$(jq -r '.Stacks[0].StackStatus // empty' <<<"${STACKD:-null}")
stack_out() { jq -r --arg k "$1" '.Stacks[0].Outputs[]? | select(.OutputKey==$k) | .OutputValue' <<<"${STACKD:-null}"; }
stack_res() {   # physical id of a stack resource, or empty (fails closed on errors)
  local d; [[ -z "$STACK_STATUS" ]] && return 0
  d=$(rd 'ValidationError' cloudformation describe-stack-resources --stack-name "$STACK" --logical-resource-id "$1"); jq -r '.StackResources[0].PhysicalResourceId // empty' <<<"${d:-null}"; }
JOURNALED() { [[ -f "$JOURNAL" ]] && jq -e --arg t "$1" 'select(.target==$t)' "$JOURNAL" >/dev/null 2>&1; }

# Desired values ----------------------------------------------------------------------------------------
OUR_LC=$(jq -nc --arg p "$PREFIX/" '[
 {ID:"ricarti-preview-abort-incomplete-1-day",Status:"Enabled",Filter:{Prefix:$p},AbortIncompleteMultipartUpload:{DaysAfterInitiation:1}},
 {ID:"ricarti-preview-delete-infected-7-days",Status:"Enabled",Filter:{And:{Prefix:$p,Tags:[{Key:"GuardDutyMalwareScanStatus",Value:"THREATS_FOUND"}]}},Expiration:{Days:7}},
 {ID:"ricarti-preview-old-versions-30-days",Status:"Enabled",Filter:{Prefix:$p},NoncurrentVersionExpiration:{NoncurrentDays:30}}]')
OUR_CORS=$(jq -nc '[{ID:"ricarti-preview-uploads",AllowedMethods:["PUT"],AllowedHeaders:["content-type"],ExposeHeaders:["ETag"],MaxAgeSeconds:3000,
 AllowedOrigins:["https://ricarti-drywall-website-*-ricarti.vercel.app"]}]')
OUR_STMTS=$(jq -nc --arg b "$BUCKET" --arg p "$PREFIX" --arg s "$SCAN_ROLE_ARN" '[
 {Sid:"RicartiGateAPreviewTlsOnly",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:"arn:aws:s3:::\($b)/\($p)/*",
  Condition:{Bool:{"aws:SecureTransport":"false"}}},
 {Sid:"RicartiGateAPreviewDownloadOnlyWhenClean",Effect:"Deny",Principal:"*",Action:["s3:GetObject","s3:GetObjectVersion"],
  Resource:"arn:aws:s3:::\($b)/\($p)/*",
  Condition:{StringNotEquals:{"s3:ExistingObjectTag/GuardDutyMalwareScanStatus":"NO_THREATS_FOUND"},ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"RicartiGateAPreviewOnlyScannerTags",Effect:"Deny",Principal:"*",
  Action:["s3:PutObjectTagging","s3:PutObjectVersionTagging","s3:DeleteObjectTagging","s3:DeleteObjectVersionTagging"],
  Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{ArnNotEquals:{"aws:PrincipalArn":$s}}}]')

# ================================================================================================ VERIFY
if [[ "$MODE" == verify ]]; then
  say "VERIFY (read-only; no file or record is touched)"
  FAILS=0
  chk() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS=$((FAILS+1)); fi; }
  is() { [[ "$1" == "$2" ]] && echo true || echo false; }
  chk "Public-access block: all 4 on" "$(jq -r '. != null and ([.[]] | all)' <<<"$P_NOW")"
  chk "ACLs disabled (BucketOwnerEnforced)" "$(is "$(jq -r '.Rules[0].ObjectOwnership // empty' <<<"$O_NOW")" BucketOwnerEnforced)"
  chk "Default encryption SSE-S3 (scanner needs no KMS key)" "$(is "$ENC_ALG" AES256)"
  chk "Versioning Enabled" "$(is "$(jq -r .Status <<<"$V_NOW")" Enabled)"
  chk "Lifecycle: the 3 Preview rules present exactly as written" "$(jq -r --argjson o "$OUR_LC" '. as $d | [$o[] | select(. as $x | ($d.Rules|index([$x])))] | length == 3' <<<"$L_NOW")"
  chk "Lifecycle: every Ricarti rule is limited to $PREFIX/ (cannot reach other documents)" \
      "$(jq -r --arg p "$PREFIX/" '[.Rules[] | select(.ID|startswith("ricarti-")) | (.Filter.Prefix // .Filter.And.Prefix // "")] | all(. == $p)' <<<"$L_NOW")"
  chk "Lifecycle: no rule expires current files outside the infected-file rule" \
      "$(jq -r '[.Rules[] | select(.ID|startswith("ricarti-")) | select(.Expiration != null) | .Filter.And.Tags[0].Value // ""] | all(. == "THREATS_FOUND")' <<<"$L_NOW")"
  chk "CORS: Preview upload rule present exactly" "$(jq -r --argjson o "$OUR_CORS" '[.CORSRules[] | select(. == $o[0])] | length == 1' <<<"$C_NOW")"
  chk "Bucket policy: the 3 Gate A statements present exactly" "$(jq -r --argjson o "$OUR_STMTS" '. as $d | [$o[] | select(. as $x | ($d.Statement|index([$x])))] | length == 3' <<<"$POL_NOW")"
  chk "Table TTL on expiresAt" "$(is "$TTL_NOW" "ENABLED expiresAt")"
  GSI_FULL=$(jq -c '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | {k:[.KeySchema[]|.AttributeName+":"+.KeyType], p:.Projection.ProjectionType, s:.IndexStatus}]' <<<"$TDESC")
  chk "Index gsi1: gsi1pk HASH / gsi1sk RANGE, projection ALL, ACTIVE" "$(is "$GSI_FULL" '[{"k":["gsi1pk:HASH","gsi1sk:RANGE"],"p":"ALL","s":"ACTIVE"}]')"
  chk "Index attributes are strings" "$(is "$(jq -c '[.Table.AttributeDefinitions[] | select(.AttributeName|test("^gsi1")) | .AttributeName+":"+.AttributeType] | sort' <<<"$TDESC")" '["gsi1pk:S","gsi1sk:S"]')"
  PITR=$(rd '' dynamodb describe-continuous-backups --table-name "$TABLE")
  chk "Point-in-time recovery still on" "$(is "$(jq -r .ContinuousBackupsDescription.PointInTimeRecoveryDescription.PointInTimeRecoveryStatus <<<"$PITR")" ENABLED)"
  chk "Deletion protection still on" "$(jq -r '.Table.DeletionProtectionEnabled == true' <<<"$TDESC")"
  chk "Stack complete" "$( [[ "$STACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ ]] && echo true || echo false)"
  chk "OIDC provider: issuer $OIDC_HOST, audience $EXPECT_AUD" "$(jq -r --arg u "$OIDC_HOST" --arg a "$EXPECT_AUD" '. != null and .Url == $u and ([.ClientIDList[]] | index($a) != null)' <<<"${OIDC:-null}")"
  chk "Upload role trusts only this project's Preview (exact aud and sub, no wildcards)" "$(jq -r --arg h "$OIDC_HOST" --arg a "$EXPECT_AUD" --arg s "$EXPECT_SUB" --arg o "$OIDC_ARN" '
      (.Role.AssumeRolePolicyDocument.Statement // []) as $st | ($st|length) == 1 and $st[0].Effect == "Allow" and $st[0].Principal.Federated == $o
      and ($st[0].Condition|keys) == ["StringEquals"] and $st[0].Condition.StringEquals[$h+":aud"] == $a and $st[0].Condition.StringEquals[$h+":sub"] == $s' <<<"${ROLE_U:-null}")"
  PLANID=$(stack_out MalwareProtectionPlanId)
  if [[ -n "$PLANID" ]]; then MP=$(rd 'ResourceNotFoundException' guardduty get-malware-protection-plan --malware-protection-plan-id "$PLANID"); else MP=""; fi
  chk "Malware plan ACTIVE on $PREFIX/ only, tagging on, scanner role $SCAN_ROLE" "$(jq -r --arg r "$SCAN_ROLE_ARN" --arg p "$PREFIX/" --arg b "$BUCKET" '
      . != null and .Status == "ACTIVE" and .ProtectedResource.S3Bucket.BucketName == $b and .ProtectedResource.S3Bucket.ObjectPrefixes == [$p]
      and .Actions.Tagging.Status == "ENABLED" and .Role == $r' <<<"${MP:-null}")"
  BN=$(rd 'NotFoundException' budgets describe-notifications-for-budget --account-id "$ACCOUNT" --budget-name "$BUDGET")
  chk "Budget $BUDGET: alerts at 5, 10, 20 actual and 20 forecast" "$(jq -r '. != null and ([.Notifications[] | "\(.NotificationType):\(.Threshold)"] | sort) == ["ACTUAL:10","ACTUAL:20","ACTUAL:5","FORECASTED:20"]' <<<"${BN:-null}")"
  TS=$(rd 'TrailNotFoundException' cloudtrail get-trail-status --name "$TRAIL")
  chk "Audit trail logging (multi-region)" "$(jq -r --argjson t "$TRAILS" '(. != null and .IsLogging == true) or ([$t.trailList[] | select(.IsMultiRegionTrail and .Name != "'"$TRAIL"'")] | length > 0)' <<<"${TS:-null}")"
  chk "Access Analyzer active" "$(jq -r '[.analyzers[] | select(.status=="ACTIVE")] | length > 0' <<<"$ANALYZERS")"

  say "Policy simulation (IAM simulator, read-only): role permissions combined with the Gate A deny statements"
  if [[ -n "$ROLE_U" && -n "$ROLE_S" ]]; then
    PU=$(rd '' iam get-role-policy --role-name "$UPLOAD_ROLE" --policy-name uploads-least-privilege | jq -c .PolicyDocument)
    PS=$(rd '' iam get-role-policy --role-name "$SCAN_ROLE" --policy-name scan-upload-folder | jq -c .PolicyDocument)
    DENY=$(jq -c '{Version:"2012-10-17", Statement:[.[] | del(.Principal)]}' <<<"$OUR_STMTS")   # Principal "*" applies to every caller
    obj="arn:aws:s3:::${BUCKET}/${PREFIX}/RD-000000-SIM00/01-x.pdf"
    sim() {  # sim ROLE_POLICY ROLE_ARN ACTION RESOURCE [SCAN_TAG] -> decision
      local ctx; ctx=$(jq -nc --arg p "$2" --arg t "${5:-}" '[{ContextKeyName:"aws:PrincipalArn",ContextKeyValues:[$p],ContextKeyType:"string"},
        {ContextKeyName:"aws:SecureTransport",ContextKeyValues:["true"],ContextKeyType:"boolean"}]
        + (if $t == "" then [] else [{ContextKeyName:"s3:ExistingObjectTag/GuardDutyMalwareScanStatus",ContextKeyValues:[$t],ContextKeyType:"string"}] end)')
      rd '' iam simulate-custom-policy --policy-input-list "$1" "$DENY" --action-names "$3" --resource-arns "$4" --context-entries "$ctx" \
        | jq -r '.EvaluationResults[0].EvalDecision'
    }
    expect() { local got; got=$(sim "$2" "$3" "$4" "$5" "${6:-}"); chk "$1 (got $got)" "$(is "$got" "$7")"; }
    expect "Website role can upload to $PREFIX/"                      "$PU" "$UPLOAD_ROLE_ARN" s3:PutObject "$obj" ""                 allowed
    expect "Website role cannot read an unscanned file"               "$PU" "$UPLOAD_ROLE_ARN" s3:GetObject "$obj" ""                 explicitDeny
    expect "Website role cannot read an infected file"                "$PU" "$UPLOAD_ROLE_ARN" s3:GetObject "$obj" THREATS_FOUND      explicitDeny
    expect "Website role can read a file scanned clean"               "$PU" "$UPLOAD_ROLE_ARN" s3:GetObject "$obj" NO_THREATS_FOUND   allowed
    expect "Website role cannot set scan tags"                        "$PU" "$UPLOAD_ROLE_ARN" s3:PutObjectTagging "$obj" ""          explicitDeny
    expect "Website role cannot remove scan tags"                     "$PU" "$UPLOAD_ROLE_ARN" s3:DeleteObjectTagging "$obj" ""       explicitDeny
    expect "Website role cannot write production folder pending/"     "$PU" "$UPLOAD_ROLE_ARN" s3:PutObject "arn:aws:s3:::${BUCKET}/pending/x" "" implicitDeny
    expect "Website role cannot read other documents in the bucket"   "$PU" "$UPLOAD_ROLE_ARN" s3:GetObject "arn:aws:s3:::${BUCKET}/other/x" NO_THREATS_FOUND implicitDeny
    expect "Website role cannot scan the enquiry table"               "$PU" "$UPLOAD_ROLE_ARN" dynamodb:Scan "arn:aws:dynamodb:${REGION}:${ACCOUNT}:table/${TABLE}" "" implicitDeny
    expect "Scanner can read an unscanned upload"                     "$PS" "$SCAN_ROLE_ARN" s3:GetObject "$obj" ""                   allowed
    expect "Scanner can write the scan tag"                           "$PS" "$SCAN_ROLE_ARN" s3:PutObjectTagging "$obj" ""            allowed
    expect "Scanner can manage the bucket event notification"         "$PS" "$SCAN_ROLE_ARN" s3:PutBucketNotification "arn:aws:s3:::${BUCKET}" "" allowed
    expect "Scanner can create its EventBridge rule"                  "$PS" "$SCAN_ROLE_ARN" events:DescribeRule "arn:aws:events:${REGION}:${ACCOUNT}:rule/DO-NOT-DELETE-AmazonGuardDutyMalwareProtectionS3x" "" allowed
    expect "Scanner cannot read outside $PREFIX/"                     "$PS" "$SCAN_ROLE_ARN" s3:GetObject "arn:aws:s3:::${BUCKET}/other/x" "" implicitDeny
  else chk "Roles exist (needed for simulation)" false; fi

  say "Vercel token claims the trust policy expects (Claude compares them with the live Preview token)"
  echo "    iss = https://${OIDC_HOST}    aud = ${EXPECT_AUD}    sub = ${EXPECT_SUB}"
  say "Result: $FAILS check(s) failed"
  if [[ $FAILS == 0 ]]; then echo "Gate A verified. Send this output to Claude."; exit 0; else echo "Send this output to Claude."; exit 1; fi
fi

# ============================================================================================= SCAN-TEST
if [[ "$MODE" == scan-test ]]; then
  say "ACTIVE malware-scan test (2 tiny files in a unique test folder; removed afterwards)"
  TP="${PREFIX}/RD-000000-T$(date +%s)$RANDOM/"; FAILS=0
  read -r -p "Type TEST to upload a clean file and the harmless EICAR test file to ${TP}: " A; [[ "$A" == TEST ]] || die "Cancelled"
  printf 'Ricarti Gate A clean test file\n' >"$WORK/clean.txt"
  printf '%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' >"$WORK/eicar.txt"   # industry-standard harmless test string
  wr s3api put-object --bucket "$BUCKET" --key "${TP}00-clean.txt" --body "$WORK/clean.txt"
  wr s3api put-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" --body "$WORK/eicar.txt"
  rm -f "$WORK/eicar.txt" "$WORK/clean.txt"
  tag() { rd '' s3api get-object-tagging --bucket "$BUCKET" --key "$1" | jq -r '.TagSet[]? | select(.Key=="GuardDutyMalwareScanStatus") | .Value'; }
  C=""; E=""; for i in $(seq 1 30); do C=$(tag "${TP}00-clean.txt"); E=$(tag "${TP}01-eicar.txt"); [[ -n "$C" && -n "$E" ]] && break; sleep 10; done
  [[ "$C" == NO_THREATS_FOUND ]] && ok "PASS  clean file tagged NO_THREATS_FOUND" || { printf '  %s[FAIL]%s clean file tag: %s\n' "$R" "$N" "${C:-none}"; FAILS=$((FAILS+1)); }
  [[ "$E" == THREATS_FOUND ]] && ok "PASS  test virus tagged THREATS_FOUND" || { printf '  %s[FAIL]%s test virus tag: %s\n' "$R" "$N" "${E:-none}"; FAILS=$((FAILS+1)); }
  if aws s3api get-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" "$WORK/x" >/dev/null 2>"$ERRF"; then
    printf '  %s[FAIL]%s infected file could be downloaded\n' "$R" "$N"; FAILS=$((FAILS+1))
  elif grep -q 'AccessDenied' "$ERRF"; then ok "PASS  infected file cannot be downloaded (AccessDenied)"
  else printf '  %s[FAIL]%s unexpected error: %s\n' "$R" "$N" "$(head -c 200 "$ERRF")"; FAILS=$((FAILS+1)); fi
  rm -f "$WORK/x"
  V=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$TP" | jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}]')
  [[ "$V" != "[]" ]] && wr s3api delete-objects --bucket "$BUCKET" --delete "{\"Objects\":$V,\"Quiet\":true}"
  ok "Test folder ${TP} and all its versions removed"
  say "Result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && exit 0 || exit 1
fi

# ============================================================================================== ROLLBACK
if [[ "$MODE" == rollback ]]; then
  say "ROLLBACK — reverse exactly what apply recorded in $JOURNAL"
  [[ -s "$JOURNAL" ]] || die "No recorded changes; nothing to roll back"
  echo "  First set RD_UPLOADS_ENABLED=false in Vercel (Preview) and redeploy, so no upload is in progress."
  read -r -p "Type ROLLBACK to continue: " A; [[ "$A" == ROLLBACK ]] || die "Cancelled"
  MANUAL=0
  keep() { warn "KEPT: $1"; MANUAL=$((MANUAL+1)); }
  # Remove from list L (current) exactly the items that apply added (in AFTER but not in BEFORE). Others stay.
  minus_added() { jq -c --argjson b "${2:-[]}" --argjson a "${3:-[]}" '. as $cur | ([$a[] | select(. as $x | ($b|index([$x]))|not)]) as $added | [$cur[] | select(. as $x | ($added|index([$x]))|not)]' <<<"$1"; }
  tac "$JOURNAL" | while IFS= read -r E; do
    K=$(jq -r .kind <<<"$E"); T=$(jq -r .target <<<"$E"); BEF=$(jq -c .before <<<"$E"); AFT=$(jq -c .after <<<"$E")
    case "$T" in
      pab|ownership|encryption)
        case "$T" in
          pab) CUR=$(rd 'NoSuchPublicAccessBlockConfiguration' s3api get-public-access-block --bucket "$BUCKET" | jq -c '.PublicAccessBlockConfiguration // null');;
          ownership) CUR=$(rd 'OwnershipControlsNotFoundError' s3api get-bucket-ownership-controls --bucket "$BUCKET" | jq -c '.OwnershipControls // null');;
          encryption) CUR=$(rd 'ServerSideEncryptionConfigurationNotFoundError' s3api get-bucket-encryption --bucket "$BUCKET" | jq -c '.ServerSideEncryptionConfiguration // null');;
        esac
        if [[ "$(canon "${CUR:-null}")" != "$(canon "$AFT")" ]]; then keep "$T was changed after Gate A; left as it is"; continue; fi
        if [[ "$BEF" == null ]]; then
          case "$T" in pab) wr s3api delete-public-access-block --bucket "$BUCKET";; ownership) wr s3api delete-bucket-ownership-controls --bucket "$BUCKET";; encryption) wr s3api delete-bucket-encryption --bucket "$BUCKET";; esac
        else
          case "$T" in pab) wr s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration "$BEF";;
                       ownership) wr s3api put-bucket-ownership-controls --bucket "$BUCKET" --ownership-controls "$BEF";;
                       encryption) wr s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration "$BEF";; esac
        fi; ok "$T restored to its value before Gate A";;
      versioning)
        CUR=$(rd '' s3api get-bucket-versioning --bucket "$BUCKET" | jq -r '.Status // ""')
        if [[ "$CUR" == Enabled && "$(jq -r '.Status // ""' <<<"$BEF")" != Enabled ]]; then
          wr s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Suspended
          ok "versioning suspended (it was off before; versions already kept remain until you delete them)"
        else keep "versioning is '$CUR'; not changed"; fi;;
      lifecycle|cors|policy)
        case "$T" in
          lifecycle) DOC=$(rd 'NoSuchLifecycleConfiguration' s3api get-bucket-lifecycle-configuration --bucket "$BUCKET"); FIELD=Rules;;
          cors) DOC=$(rd 'NoSuchCORSConfiguration' s3api get-bucket-cors --bucket "$BUCKET"); FIELD=CORSRules;;
          policy) DOC=$(rd 'NoSuchBucketPolicy' s3api get-bucket-policy --bucket "$BUCKET"); if [[ -n "$DOC" ]]; then DOC=$(jq -r .Policy <<<"$DOC"); fi; FIELD=Statement;;
        esac
        CURL=$(jq -c ".${FIELD} // []" <<<"${DOC:-null}"); NEWL=$(minus_added "$CURL" "$(jq -c ".${FIELD} // []" <<<"$BEF")" "$(jq -c ".${FIELD} // []" <<<"$AFT")")
        if [[ "$(canon "$CURL")" == "$(canon "$NEWL")" ]]; then ok "$T: Gate A entries already gone"; continue; fi
        [[ "$(canon "$CURL")" != "$(canon "$(jq -c ".${FIELD}" <<<"$AFT")")" ]] && keep "$T has other changes made after Gate A; only the Gate A entries are removed"
        if [[ "$NEWL" == "[]" ]]; then
          case "$T" in lifecycle) wr s3api delete-bucket-lifecycle --bucket "$BUCKET";; cors) wr s3api delete-bucket-cors --bucket "$BUCKET";; policy) wr s3api delete-bucket-policy --bucket "$BUCKET";; esac
        else
          case "$T" in lifecycle) wr s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration "{\"Rules\":$NEWL}";;
                       cors) wr s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "{\"CORSRules\":$NEWL}";;
                       policy) wr s3api put-bucket-policy --bucket "$BUCKET" --policy "$(jq -c --argjson s "$NEWL" '.Statement=$s' <<<"$DOC")";; esac
        fi; ok "$T: Gate A entries removed, everything else kept";;
      notification)
        CUR=$(rd '' s3api get-bucket-notification-configuration --bucket "$BUCKET")
        if [[ "$(canon "$CUR")" == "$(canon "$AFT")" ]]; then wr s3api put-bucket-notification-configuration --bucket "$BUCKET" --notification-configuration "$BEF"; ok "event notifications restored"
        else keep "bucket event notifications changed after Gate A; left as they are"; fi;;
      ttl)
        CUR=$(rd 'ResourceNotFoundException' dynamodb describe-time-to-live --table-name "$TABLE" | jq -r '.TimeToLiveDescription | "\(.TimeToLiveStatus) \(.AttributeName)"')
        if [[ "$CUR" == "ENABLED expiresAt" ]]; then wr dynamodb update-time-to-live --table-name "$TABLE" --time-to-live-specification Enabled=false,AttributeName=expiresAt; ok "TTL disabled (it was off before)"
        else keep "TTL is '$CUR'; not changed"; fi;;
      gsi1)
        CUR=$(rd 'ResourceNotFoundException' dynamodb describe-table --table-name "$TABLE" | jq -c '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1")] | length')
        if [[ "$CUR" == 1 ]]; then wr dynamodb update-table --table-name "$TABLE" --global-secondary-index-updates '[{"Delete":{"IndexName":"gsi1"}}]'; ok "index gsi1 deleted (records untouched)"
        else ok "index gsi1 already gone"; fi;;
      stack)
        if [[ -n "$(rd 'ValidationError' cloudformation describe-stacks --stack-name "$STACK")" ]]; then
          wr cloudformation delete-stack --stack-name "$STACK"; aws cloudformation wait stack-delete-complete --stack-name "$STACK"
          ok "stack deleted (upload role, scanner role, malware plan; OIDC provider and budget only if this stack created them)"
        else ok "stack already gone"; fi;;
      trail)
        if [[ -n "$(rd 'TrailNotFoundException' cloudtrail get-trail --name "$TRAIL")" ]]; then wr cloudtrail delete-trail --name "$TRAIL"; ok "trail deleted (log files kept)"; else ok "trail already gone"; fi;;
      trail-logging) :;;   # removed with the trail
      analyzer)
        if [[ -n "$(rd 'ResourceNotFoundException' accessanalyzer get-analyzer --analyzer-name "$ANALYZER")" ]]; then wr accessanalyzer delete-analyzer --analyzer-name "$ANALYZER"; ok "analyzer deleted"; else ok "analyzer already gone"; fi;;
      logbucket|logbucket-*) [[ "$T" == logbucket ]] && keep "log bucket $LOGBUCKET holds the audit logs; delete it in the S3 console when no longer needed";;
      *) keep "unknown journal entry $T";;
    esac
  done
  mv "$JOURNAL" "$WORK/journal.rolledback-$STAMP.jsonl"
  say "Rollback finished. Items marked KEPT above were deliberately left in place."
  exit 0
fi

# ============================================================================================ PLAN / APPLY
if [[ "$MODE" == apply ]]; then
  read -r -p "Type APPLY to make the Gate A changes in account $ACCOUNT: " A; [[ "$A" == APPLY ]] || die "Cancelled"
  if [[ -f "$JOURNAL" ]]; then cp -p "$JOURNAL" "$WORK/journal.before-$STAMP.jsonl"; fi
fi

say "Safety checks (stop on anything unexpected)"
[[ -z "$STACK_STATUS" || "$STACK_STATUS" =~ _COMPLETE$ ]] || die "Stack $STACK is in state $STACK_STATUS"
if [[ -n "$STACK_STATUS" && "$STACK_STATUS" != ROLLBACK_COMPLETE ]] && ! JOURNALED stack; then die "Stack $STACK exists but was not created by this script"; fi
[[ -z "$ROLE_U$ROLE_S" || -n "$STACK_STATUS" ]] || die "Role $UPLOAD_ROLE or $SCAN_ROLE exists outside the stack"
for p in $(jq -r '.MalwareProtectionPlans[]?.MalwareProtectionPlanId' <<<"$PLANS"); do
  BN=$(rd 'ResourceNotFoundException' guardduty get-malware-protection-plan --malware-protection-plan-id "$p" | jq -r '.ProtectedResource.S3Bucket.BucketName // empty')
  [[ "$BN" == "$BUCKET" && -z "$STACK_STATUS" ]] && die "A malware protection plan ($p) already protects this bucket; Claude will adapt the stack to it"
done
[[ -z "$ENC_ALG" || "$ENC_ALG" == AES256 ]] || die "Bucket uses $ENC_ALG; the scanner role has no KMS permission. Claude will add it before apply"
CREATE_OIDC=true; OIDC_PARAM=""
if [[ -n "$OIDC" ]]; then
  [[ "$(jq -r .Url <<<"$OIDC")" == "$OIDC_HOST" ]] || die "Existing OIDC provider has URL $(jq -r .Url <<<"$OIDC")"
  [[ "$(jq -r --arg a "$EXPECT_AUD" '[.ClientIDList[]]|index($a) != null' <<<"$OIDC")" == true ]] || die "Existing OIDC provider lacks audience $EXPECT_AUD"
  OWNER=$(stack_res VercelOidcProvider)
  if [[ "$OWNER" != "$OIDC_ARN" ]]; then CREATE_OIDC=false; OIDC_PARAM="$OIDC_ARN"; ok "Vercel OIDC provider exists with the right issuer and audience: reused, never deleted by rollback"; fi
fi
CREATE_BUDGET=true
if [[ -n "$BUDG" ]]; then
  OWNB=$(stack_res MonthlyBudget)
  if [[ -z "$OWNB" ]]; then CREATE_BUDGET=false; warn "Budget $BUDGET already exists and is managed elsewhere: left unchanged (verify checks its 4 alerts)"; fi
fi
[[ "$GSI_NOW" == "[]" || "$GSI_NOW" == '[{"k":["gsi1pk:HASH","gsi1sk:RANGE"],"p":"ALL"}]' ]] || die "Index gsi1 exists with a different schema: $GSI_NOW"
[[ "$TTL_NOW" =~ ^(DISABLED|ENABLED\ expiresAt|ENABLING\ expiresAt) ]] || die "TTL is '$TTL_NOW' (another attribute): Claude will adapt the code instead"
for s in $(jq -r '.[].Sid' <<<"$OUR_STMTS"); do
  HAVE=$(jq -c --arg s "$s" '[.Statement[]? | select(.Sid==$s)][0] // empty' <<<"$POL_NOW"); WANT=$(jq -c --arg s "$s" '.[] | select(.Sid==$s)' <<<"$OUR_STMTS")
  [[ -z "$HAVE" || "$(canon "$HAVE")" == "$(canon "$WANT")" ]] || die "Bucket policy statement $s exists with different content"
done
ok "No conflict. Everything below is limited to $PREFIX/ in the bucket, the Preview role and the existing table."

# ---------------------------------------------------------------------------------------- A-2 bucket (Preview)
say "A-2 Bucket protections (bucket-wide settings that only add protection; no object is touched)"
P_WANT='{"BlockPublicAcls":true,"IgnorePublicAcls":true,"BlockPublicPolicy":true,"RestrictPublicBuckets":true}'
[[ "$(canon "$P_NOW")" == "$(canon "$P_WANT")" ]] && ok "Public-access block: all 4 on" || \
  change "Turn on all 4 public-access block settings" bucket pab "$P_NOW" "$P_WANT" -- s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration "$P_WANT"
O_WANT='{"Rules":[{"ObjectOwnership":"BucketOwnerEnforced"}]}'
[[ "$(canon "$O_NOW")" == "$(canon "$O_WANT")" ]] && ok "ACLs disabled (BucketOwnerEnforced)" || \
  change "Disable ACLs (BucketOwnerEnforced)" bucket ownership "$O_NOW" "$O_WANT" -- s3api put-bucket-ownership-controls --bucket "$BUCKET" --ownership-controls "$O_WANT"
E_WANT='{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'
[[ "$ENC_ALG" == AES256 ]] && ok "Default encryption SSE-S3: kept as it is" || \
  change "Turn on default encryption (SSE-S3, no cost)" bucket encryption "$E_NOW" "$E_WANT" -- s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration "$E_WANT"
[[ "$(jq -r .Status <<<"$V_NOW")" == Enabled ]] && ok "Versioning on" || \
  change "Turn on versioning (protects against accidental delete/overwrite)" bucket versioning "$V_NOW" '{"Status":"Enabled"}' -- s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled

say "A-2 Lifecycle, CORS and bucket policy — Preview folder $PREFIX/ only"
L_NEW=$(jq -c --argjson o "$OUR_LC" '. as $d | {Rules: ($d.Rules + [$o[] | select(. as $x | ($d.Rules|index([$x]))|not)])}' <<<"$L_NOW")
for id in $(jq -r '.[].ID' <<<"$OUR_LC"); do
  H=$(jq -c --arg i "$id" '[.Rules[] | select(.ID==$i)]' <<<"$L_NOW"); W=$(jq -c --arg i "$id" '[.[] | select(.ID==$i)]' <<<"$OUR_LC")
  [[ "$H" == "[]" || "$(canon "$H")" == "$(canon "$W")" ]] || die "Lifecycle rule $id exists with different content"
done
[[ "$(canon "$L_NEW")" == "$(canon "$L_NOW")" ]] && ok "Lifecycle rules in place" || \
  change "Lifecycle: add 3 rules for $PREFIX/ (abort unfinished uploads 1 day; infected files 7 days; old versions 30 days). Keeps $(jq '.Rules|length' <<<"$L_NOW") existing rule(s)" \
    bucket lifecycle "$L_NOW" "$L_NEW" -- s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration "$L_NEW"
H=$(jq -c '[.CORSRules[] | select(.ID=="ricarti-preview-uploads")]' <<<"$C_NOW")
[[ "$H" == "[]" || "$(canon "$H")" == "$(canon "$OUR_CORS")" ]] || die "CORS rule ricarti-preview-uploads exists with different content"
C_NEW=$(jq -c --argjson o "$OUR_CORS" '. as $d | {CORSRules: ($d.CORSRules + [$o[] | select(. as $x | ($d.CORSRules|index([$x]))|not)])}' <<<"$C_NOW")
[[ "$(canon "$C_NEW")" == "$(canon "$C_NOW")" ]] && ok "CORS rule in place" || \
  change "CORS: browser uploads (PUT) from this project's Preview addresses only. Keeps $(jq '.CORSRules|length' <<<"$C_NOW") existing rule(s)" \
    bucket cors "$C_NOW" "$C_NEW" -- s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "$C_NEW"
POL_NEW=$(jq -c --argjson o "$OUR_STMTS" '. as $d | .Statement = ($d.Statement + [$o[] | select(. as $x | ($d.Statement|index([$x]))|not)])' <<<"$POL_NOW")
[[ "$(canon "$POL_NEW")" == "$(canon "$POL_NOW")" ]] && ok "Bucket policy statements in place" || \
  change "Bucket policy for $PREFIX/: TLS only; download only when GuardDuty marked clean; only GuardDuty may tag. Keeps $(jq '.Statement|length' <<<"$POL_NOW") existing statement(s)" \
    bucket policy "$POL_BEFORE" "$POL_NEW" -- s3api put-bucket-policy --bucket "$BUCKET" --policy "$POL_NEW"

# --------------------------------------------------------------------------------------------- A-3 table
say "A-3 Existing table: TTL and work-list index (no record is read or changed)"
echo "  TTL removes only rows carrying expiresAt: unsent drafts (24 h) and daily upload counters (48 h)."
echo "  Submitted enquiries never carry it, and the website removes it from their file rows at submission."
if [[ "$TTL_NOW" =~ ^(ENABLED|ENABLING)\ expiresAt ]]; then ok "TTL on expiresAt"
else change "Enable TTL on expiresAt" table ttl '{"Status":"DISABLED"}' '{"Status":"ENABLED","AttributeName":"expiresAt"}' -- \
       dynamodb update-time-to-live --table-name "$TABLE" --time-to-live-specification Enabled=true,AttributeName=expiresAt; fi
if [[ "$GSI_NOW" != "[]" ]]; then ok "Index gsi1 exists with the expected schema"
else
  change "Create index gsi1 (gsi1pk HASH / gsi1sk RANGE, on-demand): work lists for email retry and scan results" table gsi1 null '{"IndexName":"gsi1"}' -- \
    dynamodb update-table --table-name "$TABLE" --attribute-definitions AttributeName=gsi1pk,AttributeType=S AttributeName=gsi1sk,AttributeType=S \
    --global-secondary-index-updates '[{"Create":{"IndexName":"gsi1","KeySchema":[{"AttributeName":"gsi1pk","KeyType":"HASH"},{"AttributeName":"gsi1sk","KeyType":"RANGE"}],"Projection":{"ProjectionType":"ALL"}}}]'
  if [[ "$MODE" == apply ]]; then
    S=""; for i in $(seq 1 60); do S=$(rd '' dynamodb describe-table --table-name "$TABLE" | jq -r '.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | .IndexStatus'); [[ "$S" == ACTIVE ]] && break; sleep 10; done
    [[ "$S" == ACTIVE ]] && ok "gsi1 ACTIVE" || warn "gsi1 still $S; verify re-checks it"
  fi
fi

# ---------------------------------------------------------------------------------- A-4 / A-5 stack
say "A-4/A-5 Stack $STACK: Vercel OIDC, Preview upload role, malware scanning of $PREFIX/, budget alerts"
TEMPLATE="$WORK/website-uploads.yaml"
cat >"$TEMPLATE" <<'RICARTI_TEMPLATE'
# Ricarti Drywall — website uploads infrastructure (Task 010-A / 010-B), ca-central-1.
# REUSES the existing private S3 bucket and DynamoDB table (passed as parameters); it creates only what is missing:
#   - Vercel OIDC identity provider (optional, if not already present) and one least-privilege role per environment
#   - GuardDuty Malware Protection plan for this environment's folder (+ its service role)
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
  KeyPrefix:
    Type: String
    AllowedValues: [preview, pending]
    Default: preview
    Description: Folder this environment may use (preview/ for Preview, pending/ for production) - keeps them isolated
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
                'oidc.vercel.com/ricarti:sub': !Sub 'owner:ricarti:project:${VercelProjectName}:environment:${VercelEnvironment}'
      Policies:
        - PolicyName: uploads-least-privilege
          PolicyDocument:
            Version: '2012-10-17'
            Statement:
              # No tagging permission: only GuardDuty may set the scan tag. GetObject works only on files GuardDuty
              # tagged NO_THREATS_FOUND (enforced by the bucket policy for every principal except the scan role).
              - Sid: UploadOwnFolderOnly
                Effect: Allow
                Action: [s3:PutObject, s3:AbortMultipartUpload, s3:ListMultipartUploadParts, s3:DeleteObject, s3:GetObject, s3:GetObjectTagging]
                Resource: !Sub arn:aws:s3:::${BucketName}/${KeyPrefix}/*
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
        - PolicyName: scan-upload-folder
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
                Resource: !Sub arn:aws:s3:::${BucketName}/${KeyPrefix}/*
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
          ObjectPrefixes: [!Sub '${KeyPrefix}/']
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
    Description: Role GuardDuty uses to scan uploads (the only principal allowed to tag them or read unscanned files)
    Value: !GetAtt MalwareScanRole.Arn
  MalwareProtectionPlanId:
    Value: !Ref MalwareProtectionPlan
  KeyPrefix:
    Value: !Ref KeyPrefix
RICARTI_TEMPLATE
rd '' cloudformation validate-template --template-body "file://$TEMPLATE" >/dev/null; ok "Template valid"
PARAMS=(BucketName="$BUCKET" TableName="$TABLE" VercelTeamSlug="$TEAM" VercelProjectName="$PROJECT" VercelEnvironment=preview KeyPrefix="$PREFIX"
        CreateOidcProvider="$CREATE_OIDC" ExistingOidcProviderArn="$OIDC_PARAM" CreateBudget="$CREATE_BUDGET" BudgetEmail=cris@ricartidrywall.ca)
if [[ "$MODE" == apply ]]; then
  if [[ "$STACK_STATUS" == ROLLBACK_COMPLETE ]]; then todo "Remove the failed first attempt (it holds nothing)"; wr cloudformation delete-stack --stack-name "$STACK"; aws cloudformation wait stack-delete-complete --stack-name "$STACK"; STACK_STATUS=""; fi
  todo "Create/update stack (2-5 minutes)"
  if ! aws cloudformation deploy --stack-name "$STACK" --template-file "$TEMPLATE" --capabilities CAPABILITY_NAMED_IAM \
       --no-fail-on-empty-changeset --parameter-overrides "${PARAMS[@]}" --tags "${TAGS[@]}" 2>"$ERRF"; then
    rd 'ValidationError' cloudformation describe-stack-events --stack-name "$STACK" | jq -r '.StackEvents[]? | select(.ResourceStatus|test("FAILED")) | "    \(.LogicalResourceId): \(.ResourceStatusReason)"' | head -6
    [[ -z "$STACK_STATUS" ]] && journal stack stack null '{"created":"failed-attempt"}'
    die "Stack failed; AWS rolled it back automatically. $(head -c 300 "$ERRF")"
  fi
  [[ -z "$STACK_STATUS" ]] && journal stack stack null '{"created":true}'
  ok "Stack $(rd '' cloudformation describe-stacks --stack-name "$STACK" | jq -r '.Stacks[0].StackStatus')"
  NOTIF_AFTER=$(rd '' s3api get-bucket-notification-configuration --bucket "$BUCKET"); NOTIF_AFTER=$(jq -c '. // {}' <<<"${NOTIF_AFTER:-null}")
  if [[ "$(canon "$NOTIF_AFTER")" != "$(canon "$NOTIF_NOW")" ]]; then journal bucket notification "$NOTIF_NOW" "$NOTIF_AFTER"; ok "Event notification set by the malware plan recorded"; fi
else todo "WOULD: create/update stack with: ${PARAMS[*]}"; fi

# ------------------------------------------------------------------------------ A-6 audit trail, analyzer
say "A-6 Audit trail (management events only; first copy free) and Access Analyzer (free)"
if [[ "$(jq -r '[.trailList[] | select(.IsMultiRegionTrail and .Name != "'"$TRAIL"'")] | length' <<<"$TRAILS")" != 0 ]]; then
  ok "A multi-region trail already exists: reused (a second copy would be billed)"
else
  if [[ -n "$LOGLOC" ]]; then
    JOURNALED logbucket || die "Bucket $LOGBUCKET exists but was not created by this script"
    ok "Log bucket exists (created by this script)"
  else
    change "Create private log bucket $LOGBUCKET" logbucket logbucket null '{"created":true}' -- s3api create-bucket --bucket "$LOGBUCKET" --create-bucket-configuration LocationConstraint="$REGION"
    change "Log bucket: block public access" logbucket logbucket-pab null '{}' -- s3api put-public-access-block --bucket "$LOGBUCKET" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
    change "Log bucket: delete logs after 365 days" logbucket logbucket-lifecycle null '{}' -- s3api put-bucket-lifecycle-configuration --bucket "$LOGBUCKET" --lifecycle-configuration '{"Rules":[{"ID":"ricarti-logs-365-days","Status":"Enabled","Filter":{"Prefix":""},"Expiration":{"Days":365},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]}'
    change "Log bucket: tags" logbucket logbucket-tags null '{}' -- s3api put-bucket-tagging --bucket "$LOGBUCKET" --tagging 'TagSet=[{Key=Company,Value=RicartiDrywall},{Key=Project,Value=DigitalTransformation},{Key=DataClassification,Value=Confidential}]'
  fi
  TRAIL_ARN="arn:aws:cloudtrail:${REGION}:${ACCOUNT}:trail/${TRAIL}"
  LOGPOL=$(jq -nc --arg b "$LOGBUCKET" --arg a "$ACCOUNT" --arg t "$TRAIL_ARN" '{Version:"2012-10-17",Statement:[
    {Sid:"CloudTrailAclCheck",Effect:"Allow",Principal:{Service:"cloudtrail.amazonaws.com"},Action:"s3:GetBucketAcl",Resource:"arn:aws:s3:::\($b)",Condition:{StringEquals:{"aws:SourceArn":$t}}},
    {Sid:"CloudTrailWrite",Effect:"Allow",Principal:{Service:"cloudtrail.amazonaws.com"},Action:"s3:PutObject",Resource:"arn:aws:s3:::\($b)/AWSLogs/\($a)/*",Condition:{StringEquals:{"aws:SourceArn":$t,"s3:x-amz-acl":"bucket-owner-full-control"}}},
    {Sid:"DenyInsecureTransport",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:["arn:aws:s3:::\($b)","arn:aws:s3:::\($b)/*"],Condition:{Bool:{"aws:SecureTransport":"false"}}}]}')
  LP_NOW=""; if [[ -n "$LOGLOC" ]]; then LPR=$(rd 'NoSuchBucketPolicy' s3api get-bucket-policy --bucket "$LOGBUCKET"); LP_NOW=$(jq -r '.Policy // empty' <<<"${LPR:-null}"); fi
  [[ -n "$LP_NOW" && "$(canon "$LP_NOW")" == "$(canon "$LOGPOL")" ]] && ok "Log bucket policy in place" || \
    change "Log bucket policy: only this trail may write; TLS only" logbucket logbucket-policy null '{}' -- s3api put-bucket-policy --bucket "$LOGBUCKET" --policy "$LOGPOL"
  if [[ -n "$(rd 'TrailNotFoundException' cloudtrail get-trail --name "$TRAIL")" ]]; then ok "Trail $TRAIL exists"
  else change "Create multi-region trail $TRAIL (management events, log-file validation)" trail trail null '{"created":true}' -- \
         cloudtrail create-trail --name "$TRAIL" --s3-bucket-name "$LOGBUCKET" --is-multi-region-trail --include-global-service-events \
         --enable-log-file-validation --tags-list Key=Company,Value=RicartiDrywall Key=Project,Value=DigitalTransformation; fi
  LOGGING=$(rd 'TrailNotFoundException' cloudtrail get-trail-status --name "$TRAIL" | jq -r '.IsLogging // false')
  [[ "$LOGGING" == true ]] && ok "Trail logging" || change "Start logging" trail trail-logging null '{}' -- cloudtrail start-logging --name "$TRAIL"
fi
[[ "$(jq -r '[.analyzers[] | select(.status=="ACTIVE")] | length' <<<"$ANALYZERS")" != 0 ]] && ok "Access Analyzer exists" || \
  change "Create IAM Access Analyzer (external access, free)" analyzer analyzer null '{"created":true}' -- accessanalyzer create-analyzer --analyzer-name "$ANALYZER" --type ACCOUNT --tags Company=RicartiDrywall,Project=DigitalTransformation

# ------------------------------------------------------------------------------------- A-7 Vercel values
say "A-7 Vercel values — Preview, branch preview/task-010-storage-uploads only (production gets none)"
STACKD=$(rd 'ValidationError' cloudformation describe-stacks --stack-name "$STACK"); ROLE_OUT=$(stack_out UploadsRoleArn)
cat <<EOF
    RD_UPLOADS_ENABLED = true
    RD_S3_BUCKET       = $BUCKET
    RD_S3_PREFIX       = $PREFIX
    RD_DDB_TABLE       = $TABLE
    RD_DDB_KEY         = enquiryId
    RD_AWS_REGION      = $REGION
    AWS_ROLE_ARN       = ${ROLE_OUT:-$UPLOAD_ROLE_ARN}
  The two app secrets are created separately and never printed:  bash ricarti-gate-a.sh secrets
EOF

say "Estimated monthly cost (USD, before 13% HST; 1 USD = 1.44 CAD)"
cat <<'EOF'
  Preview (testing only) ....................................... under USD 0.50 / CAD 0.72
  Production later (Gate B), low volume ........................ about USD 1-3   / CAD 1.44-4.32
  Production later (Gate B), high volume ....................... about USD 4-12  / CAD 5.76-17.28
  Budget alerts at USD 5, 10, 20 actual and 20 forecast are WARNINGS, not limits.
  Emergency stop: set RD_UPLOADS_ENABLED=false in Vercel (Preview) and redeploy.
EOF
if [[ "$MODE" == plan ]]; then say "PLAN finished — nothing was changed."
else say "APPLY finished. Next: bash ricarti-gate-a.sh verify   then   bash ricarti-gate-a.sh scan-test"
  echo "  Record of changes (used by rollback): $JOURNAL"; fi
