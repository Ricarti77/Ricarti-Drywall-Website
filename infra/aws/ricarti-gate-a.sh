#!/usr/bin/env bash
# =====================================================================================================
#  RICARTI DRYWALL — GATE A v3.4: isolated Preview for website document uploads
#  AWS CloudShell, Canada (Central) ca-central-1, signed in with AdministratorAccess.
#
#    bash ricarti-gate-a.sh d1-check    read-only: proves what ClaudeReadOnlyAudit can and cannot do (IAM simulator)
#    bash ricarti-gate-a.sh plan        read-only: safety checks + what WOULD change (default)
#    bash ricarti-gate-a.sh apply       makes the Gate A changes; asks you to type APPLY
#    bash ricarti-gate-a.sh verify      read-only checks + IAM simulation of every role permission; exit 1 on any failure
#    bash ricarti-gate-a.sh scan-test   ACTIVE test with 2 synthetic files; always cleaned up, even if a test fails
#    bash ricarti-gate-a.sh secrets     creates the 2 Preview app secrets ONCE in a private file (never printed)
#    bash ricarti-gate-a.sh rollback    reverses only confirmed Gate A changes, after identity and drift checks
#
#  Safety model
#  - One run at a time (lock). Every mutation is journaled BEFORE it is made (intent), then marked done, then
#    re-read from AWS and marked confirmed. An interrupted run is reconciled automatically at the next start.
#  - Drift check: immediately before every write (apply and rollback) the setting is read again; if it differs
#    from the value this run planned from, the script stops without writing.
#  - Fail closed: any AWS error other than the specific "not found" (code AND message) for that call stops the script.
#  - The bucket's lifecycle configuration is NEVER written. Existing rules are classified: a rule that deletes current
#    files in preview/ stops the script; an existing old-version expiry rule must be approved by you at apply
#    (recorded with a fingerprint; verify fails if the rule later changes). DynamoDB TTL stays off.
#  - Nothing pre-existing is deleted or turned off: no stack, bucket, object, version, rule, policy statement, record,
#    encryption, versioning, ownership or public-access setting.
#  - Scope: bucket folder preview/ and the Preview Vercel environment only.
#  Remaining concurrency limit: S3 bucket-policy/CORS writes have no compare-and-swap in AWS. A console change made in
#  the ~1 second between the pre-write re-read and the write could be overwritten; the post-write re-read then stops
#  the run if our value is not present, and CloudTrail records both writes. Make no AWS console changes during a run.
# =====================================================================================================
set -Eeuo pipefail
shopt -s inherit_errexit
MODE="${1:-plan}"
export AWS_DEFAULT_REGION=ca-central-1 AWS_REGION=ca-central-1 AWS_PAGER=""
REGION=ca-central-1
ACCOUNT=137806983223
BUCKET=ricarti-private-documents-137806983223-ca-central-1-an
TABLE=ricarti-enquiries-preview
PREFIX=preview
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
SCAN_TAG=GuardDutyMalwareScanStatus
TAGS=(Company=RicartiDrywall Project=DigitalTransformation Environment=Preview)
WORK="$HOME/ricarti-gate-a"; JOURNAL="$WORK/journal.jsonl"; STAMP="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$WORK"; chmod 700 "$WORK"
ERRF="$(mktemp)"
CLEANUP=()                                     # commands to run on exit (scan-test synthetic files)
exec 8>&1                                      # original terminal, so cleanup output is visible even after a failure
on_exit() { local c; for c in "${CLEANUP[@]}"; do eval "$c" >&8 2>&8 || printf 'CLEANUP INCOMPLETE: send this output to Claude\n' >&8; done; rm -f "$ERRF"; }
trap on_exit EXIT

B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
say()  { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s[ok]%s %s\n' "$G" "$N" "$*"; }
todo() { printf '  %s[change]%s %s\n' "$Y" "$N" "$*"; }
warn() { printf '  %s[review]%s %s\n' "$Y" "$N" "$*"; }
die()  { printf '\n%s[STOPPED]%s %s\nNothing further was changed. Send this output to Claude.\n' "$R" "$N" "$*" >&2; exit 1; }
trap 'printf "\n%s[STOPPED]%s line %s: %s\nNothing after this step ran. Send this output to Claude.\n" "$R" "$N" "$LINENO" "$BASH_COMMAND" >&2' ERR

case "$MODE" in d1-check|plan|apply|verify|scan-test|secrets|rollback) ;; *) die "Use: d1-check | plan | apply | verify | scan-test | secrets | rollback";; esac
command -v jq >/dev/null || die "jq missing (preinstalled in CloudShell)"
command -v flock >/dev/null || die "flock missing (preinstalled in CloudShell)"
exec 9>"$WORK/.lock"
flock -n 9 || die "Another run of this script is in progress (lock $WORK/.lock). Wait for it to finish."

# rd ABSENT aws-args...  read; prints JSON. ABSENT = "Code1|Code2" or "Code~message-regex": only that exact "not found"
#   answer means absent (empty output); any other error (access denied, throttling, validation...) stops (fail closed)
rd() {
  local absent="$1"; shift; local out code codes msgre=""
  if out=$(aws "$@" --output json 2>"$ERRF"); then printf '%s' "$out"; return 0; fi
  code=$(sed -nE 's/.*An error occurred \(([^)]+)\).*/\1/p' "$ERRF" | head -1)
  codes="${absent%%~*}"; [[ "$absent" == *~* ]] && msgre="${absent#*~}"
  if [[ -n "$codes" && -n "$code" && "$code" =~ ^($codes)$ ]] && { [[ -z "$msgre" ]] || grep -Eq "$msgre" "$ERRF"; }; then return 0; fi
  printf '\n%s[STOPPED]%s AWS read failed (%s): aws %s\n  %s\n' "$R" "$N" "${code:-no error code}" "$*" "$(head -c 400 "$ERRF")" >&2
  exit 2
}
# wr aws-args...  write; prints JSON response; any failure stops
wr() {
  local out
  if out=$(aws "$@" --output json 2>"$ERRF"); then printf '%s' "$out"; return 0; fi
  printf '\n%s[STOPPED]%s AWS change failed: aws %s\n  %s\n' "$R" "$N" "$*" "$(head -c 400 "$ERRF")" >&2
  exit 3
}
# AWS returns IAM/S3 policy JSON normalized: a one-item list such as ["x"] may come back as "x". All comparisons use NJ.
NJ='def nj: walk(if type=="array" and length==1 and (.[0]|type) != "object" then .[0] else . end); nj'
canon() { jq -cS "$NJ" 2>/dev/null <<<"${1:-null}" || echo "\"unparseable-$RANDOM$RANDOM\""; }   # never equal to anything
# has CURRENT EXPECTED: every expected element is present with EXACTLY equal values (no substring matching), after
#   AWS normalization on both sides. Extra statements/rules added by others are allowed; any changed value is a mismatch.
SUBSET='def sub($w): if ($w|type)=="object" then (. as $c | type=="object" and ([$w|to_entries[] | . as $e | ($c|has($e.key)) and ($c[$e.key] | sub($e.value))] | all))
                elif ($w|type)=="array" then (. as $c | type=="array" and ([$w[] | . as $x | any($c[]; sub($x))] | all))
                else . == $w end;'
has()   { jq -e --argjson n "${2:-null}" "$SUBSET ($NJ) as \$c | (\$n | $NJ) as \$w | \$c | sub(\$w)" <<<"${1:-null}" >/dev/null 2>&1; }
SEQ=$( [[ -f "$JOURNAL" ]] && wc -l <"$JOURNAL" | tr -d ' ' || echo 0 )
jw() {  # jw PHASE ID TARGET BEFORE AFTER [IDENT] [MODE]   append one journal line (fsync'd)
  SEQ=$((SEQ+1))
  jq -nc --argjson s "$SEQ" --arg p "$1" --arg i "$2" --arg t "$3" --argjson b "${4:-null}" --argjson a "${5:-null}" --arg id "${6:-}" \
     --arg m "${7:-$MODE}" --arg at "$(date -u +%FT%TZ)" '{seq:$s,at:$at,mode:$m,phase:$p,id:$i,target:$t,before:$b,after:$a,ident:$id}' >>"$JOURNAL"
  sync "$JOURNAL" 2>/dev/null || sync
}

# cur TARGET  -> current value of a managed setting, in the form used for "after" (null when absent)
cur() {
  local d
  case "$1" in
    pab)        d=$(rd 'NoSuchPublicAccessBlockConfiguration' s3api get-public-access-block --bucket "$BUCKET"); jq -c '.PublicAccessBlockConfiguration // null' <<<"${d:-null}";;
    ownership)  d=$(rd 'OwnershipControlsNotFoundError' s3api get-bucket-ownership-controls --bucket "$BUCKET"); jq -c '.OwnershipControls // null' <<<"${d:-null}";;
    encryption) d=$(rd 'ServerSideEncryptionConfigurationNotFoundError' s3api get-bucket-encryption --bucket "$BUCKET"); jq -c '.ServerSideEncryptionConfiguration // null' <<<"${d:-null}";;
    versioning) d=$(rd '' s3api get-bucket-versioning --bucket "$BUCKET"); jq -c '{Status: (.Status // "")}' <<<"${d:-null}";;
    lifecycle)  d=$(rd 'NoSuchLifecycleConfiguration' s3api get-bucket-lifecycle-configuration --bucket "$BUCKET"); jq -c '{Rules: (.Rules // [])}' <<<"${d:-null}";;
    cors)       d=$(rd 'NoSuchCORSConfiguration' s3api get-bucket-cors --bucket "$BUCKET"); jq -c '{CORSRules: (.CORSRules // [])}' <<<"${d:-null}";;
    policy)     d=$(rd 'NoSuchBucketPolicy' s3api get-bucket-policy --bucket "$BUCKET"); if [[ -n "$d" ]]; then jq -r .Policy <<<"$d" | jq -c "$NJ | .Statement |= (if type==\"array\" then . else [.] end)"; else echo '{"Version":"2012-10-17","Statement":[]}'; fi;;
    notification) d=$(rd '' s3api get-bucket-notification-configuration --bucket "$BUCKET"); jq -c '. // {}' <<<"${d:-null}";;
    gsi1)       d=$(rd '' dynamodb describe-table --table-name "$TABLE"); jq -c '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | {IndexName, IndexStatus}][0] // null' <<<"$d";;
    stack)      d=$(rd 'ValidationError~does not exist' cloudformation describe-stacks --stack-name "$STACK"); if [[ -n "$d" ]]; then jq -c '.Stacks[0] | {StackId, StackStatus}' <<<"$d"; else echo null; fi;;
    logbucket)  d=$(rd 'NoSuchBucket' s3api get-bucket-location --bucket "$LOGBUCKET"); [[ -n "$d" ]] && echo '{"exists":true}' || echo null;;
    logbucket-pab) d=$(rd 'NoSuchPublicAccessBlockConfiguration|NoSuchBucket' s3api get-public-access-block --bucket "$LOGBUCKET"); jq -c '.PublicAccessBlockConfiguration // null' <<<"${d:-null}";;
    logbucket-lifecycle) d=$(rd 'NoSuchLifecycleConfiguration|NoSuchBucket' s3api get-bucket-lifecycle-configuration --bucket "$LOGBUCKET"); jq -c '{Rules: (.Rules // [])}' <<<"${d:-null}";;
    logbucket-policy) d=$(rd 'NoSuchBucketPolicy|NoSuchBucket' s3api get-bucket-policy --bucket "$LOGBUCKET"); if [[ -n "$d" ]]; then jq -r .Policy <<<"$d" | jq -c .; else echo null; fi;;
    trail)      d=$(rd 'TrailNotFoundException' cloudtrail get-trail --name "$TRAIL"); if [[ -n "$d" ]]; then jq -c '.Trail | {TrailARN, IsMultiRegionTrail}' <<<"$d"; else echo null; fi;;
    trail-logging) d=$(rd 'TrailNotFoundException' cloudtrail get-trail-status --name "$TRAIL"); jq -c '{IsLogging: (.IsLogging // false)}' <<<"${d:-null}";;
    analyzer)   d=$(rd 'ResourceNotFoundException' accessanalyzer get-analyzer --analyzer-name "$ANALYZER"); if [[ -n "$d" ]]; then jq -c '.analyzer | {arn, status}' <<<"$d"; else echo null; fi;;
    *) die "internal: unknown target $1";;
  esac
}

# mutate TARGET "description" BEFORE AFTER -- aws-args...
#   plan: prints. apply/rollback: journal intent -> change -> journal done -> re-read -> confirmed, or stop on mismatch
mutate() {
  local t="$1" d="$2" b="$3" a="$4"; shift 4; [[ "$1" == -- ]] && shift
  if [[ "$MODE" != apply && "$MODE" != rollback ]]; then todo "WOULD: $d"; return 0; fi
  local id="$MODE-$STAMP-$((SEQ+1))" now pre
  pre=$(cur "$t")                                        # drift check immediately before the write
  if [[ "$(canon "$pre")" != "$(canon "$b")" ]]; then
    jw drift "$id" "$t" "$b" "$pre"
    die "$t changed in AWS after this run read it (someone or something else modified it). Nothing was written. Run plan again."
  fi
  todo "$d"; jw intent "$id" "$t" "$b" "$a"; wr "$@" >/dev/null; jw done "$id" "$t" "$b" "$a"
  now=$(cur "$t")
  if [[ "$a" == null && "$now" != null ]]; then        # deletions that AWS finishes in the background (stack, index)
    for _ in $(seq 1 90); do sleep 10; now=$(cur "$t"); [[ "$now" == null ]] && break; done
  fi
  if [[ "$a" == null ]]; then [[ "$now" == null ]] || { jw mismatch "$id" "$t" "$b" "$now"; die "$t: AWS shows $now after the change"; }
  else has "$now" "$a" || { jw mismatch "$id" "$t" "$b" "$now"; die "$t: AWS does not show the expected value after the change"; }; fi
  jw confirmed "$id" "$t" "$b" "$a" "$(identity_of "$t" "$now")"; ok "done and confirmed"
}
identity_of() { case "$1" in stack) jq -r '.StackId // empty' <<<"$2";; trail) jq -r '.TrailARN // empty' <<<"$2";; analyzer) jq -r '.arn // empty' <<<"$2";; *) echo "";; esac; }

# ================================================================================================ SECRETS
if [[ "$MODE" == secrets ]]; then
  SDIR="$WORK/secrets"; SFILE="$SDIR/vercel-preview.env"
  if [[ -f "$SFILE" ]]; then ok "Secrets already exist (created $(date -r "$SFILE" '+%F %T')). NOT regenerated."
  else
    mkdir -p "$SDIR"; chmod 700 "$SDIR"; umask 077
    { echo "# Vercel > ricarti-drywall-website > Settings > Environment Variables > Preview, branch preview/task-010-storage-uploads, Sensitive."
      echo "# Add only if these names do not already exist there. Never send these values to anyone, including Claude."
      echo "RD_UPLOAD_SESSION_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"
      echo "CRON_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"; } >"$SFILE"
    chmod 600 "$SFILE"; ok "Created once: $SFILE (readable only by you)"
  fi
  echo "  View privately:  cat $SFILE      After pasting into Vercel:  shred -u $SFILE"
  exit 0
fi

# ============================================================================================== PREFLIGHT
say "Preflight (read-only)"
ID=$(rd '' sts get-caller-identity)
[[ "$(jq -r .Account <<<"$ID")" == "$ACCOUNT" ]] || die "Wrong account: $(jq -r .Account <<<"$ID")"
ARN=$(jq -r .Arn <<<"$ID"); ok "Account $ACCOUNT, signed in as ${ARN##*/AWSReservedSSO_}"
[[ "$ARN" == *AWSReservedSSO_AdministratorAccess* ]] || die "Run this as AdministratorAccess (now: $ARN). The script itself never needs more than it uses."

# ============================================================================================== D1-CHECK
if [[ "$MODE" == d1-check ]]; then
  say "D-1 check: effective permissions of ClaudeReadOnlyAudit (IAM simulator; no data is read)"
  ROLES=$(rd '' iam list-roles --path-prefix /aws-reserved/sso.amazonaws.com/)
  AUD_ARN=$(jq -r '[.Roles[] | select(.RoleName|startswith("AWSReservedSSO_ClaudeReadOnlyAudit_")) | .Arn] | if length==1 then .[0] else "" end' <<<"$ROLES")
  [[ -n "$AUD_ARN" ]] || die "ClaudeReadOnlyAudit role not found (or more than one)"
  AUD_NAME=${AUD_ARN##*/}
  ATT=$(rd '' iam list-attached-role-policies --role-name "$AUD_NAME" | jq -c '[.AttachedPolicies[].PolicyName] | sort')
  INL=$(rd '' iam list-role-policies --role-name "$AUD_NAME" | jq -c '.PolicyNames | sort')
  PB=$(rd '' iam get-role --role-name "$AUD_NAME" | jq -r '.Role.PermissionsBoundary.PermissionsBoundaryArn // "none"')
  echo "  Role: $AUD_NAME"
  echo "  Managed policies: $ATT    Inline: $INL    Permissions boundary: $PB"
  FAILS=0; chk() { if [[ "$2" == "$3" ]]; then ok "PASS  $1 ($2)"; else printf '  %s[FAIL]%s %s (expected %s, got %s)\n' "$R" "$N" "$1" "$3" "$2"; FAILS=$((FAILS+1)); fi; }
  [[ "$ATT" == '["AWSMCPSignInOAuthAccessPolicy","ViewOnlyAccess"]' ]] && ok "PASS  managed policies exactly ViewOnlyAccess + AWSMCPSignInOAuthAccessPolicy" || { printf '  %s[FAIL]%s unexpected managed policies\n' "$R" "$N"; FAILS=$((FAILS+1)); }
  [[ "$(jq length <<<"$INL")" == 1 ]] && ok "PASS  one inline policy (D-1)" || { printf '  %s[FAIL]%s inline policies: %s\n' "$R" "$N" "$INL"; FAILS=$((FAILS+1)); }
  sp() { rd '' iam simulate-principal-policy --policy-source-arn "$AUD_ARN" --action-names "$1" --resource-arns "$2" | jq -r '.EvaluationResults[0].EvalDecision'; }
  BA="arn:aws:s3:::${BUCKET}"; OA="arn:aws:s3:::${BUCKET}/${PREFIX}/x"; TA="arn:aws:dynamodb:${REGION}:${ACCOUNT}:table/${TABLE}"
  while IFS='|' read -r label action res want; do chk "$label" "$(sp "$action" "$res")" "$want"; done <<EOF
can read bucket public-access settings|s3:GetBucketPublicAccessBlock|$BA|allowed
can read bucket encryption|s3:GetEncryptionConfiguration|$BA|allowed
can read bucket policy|s3:GetBucketPolicy|$BA|allowed
can read lifecycle rules|s3:GetLifecycleConfiguration|$BA|allowed
can read GuardDuty malware plans|guardduty:ListMalwareProtectionPlans|*|allowed
can read budgets|budgets:ViewBudget|*|allowed
can read cost and usage|ce:GetCostAndUsage|*|allowed
can read table configuration|dynamodb:DescribeTable|$TA|allowed
cannot read bucket settings of other buckets|s3:GetBucketPolicy|arn:aws:s3:::some-other-bucket|implicitDeny
cannot list file names|s3:ListBucket|$BA|explicitDeny
cannot list file versions|s3:ListBucketVersions|$BA|explicitDeny
cannot read files|s3:GetObject|$OA|explicitDeny
cannot read file versions|s3:GetObjectVersion|$OA|explicitDeny
cannot read file tags|s3:GetObjectTagging|$OA|explicitDeny
cannot read table records (GetItem)|dynamodb:GetItem|$TA|explicitDeny
cannot query table records|dynamodb:Query|$TA|explicitDeny
cannot scan table records|dynamodb:Scan|$TA|explicitDeny
cannot export the table|dynamodb:ExportTableToPointInTime|$TA|explicitDeny
cannot read secrets|secretsmanager:GetSecretValue|*|explicitDeny
cannot read parameters|ssm:GetParameter|*|explicitDeny
cannot decrypt|kms:Decrypt|*|explicitDeny
cannot read malware findings (contain file names)|guardduty:GetFindings|*|explicitDeny
cannot upload files|s3:PutObject|$OA|implicitDeny
cannot delete files|s3:DeleteObject|$OA|implicitDeny
cannot change bucket policy|s3:PutBucketPolicy|$BA|implicitDeny
cannot change table|dynamodb:UpdateTable|$TA|implicitDeny
cannot write records|dynamodb:PutItem|$TA|implicitDeny
cannot create roles|iam:CreateRole|*|implicitDeny
cannot attach policies|iam:AttachRolePolicy|*|implicitDeny
cannot create access keys|iam:CreateAccessKey|*|implicitDeny
cannot change Identity Center|sso:PutInlinePolicyToPermissionSet|*|implicitDeny
cannot create stacks|cloudformation:CreateStack|*|implicitDeny
cannot launch servers|ec2:RunInstances|*|implicitDeny
cannot assume other roles|sts:AssumeRole|*|implicitDeny
cannot change budgets|budgets:ModifyBudget|*|implicitDeny
cannot read log contents|logs:GetLogEvents|*|implicitDeny
cannot download function code|lambda:GetFunction|*|implicitDeny
EOF
  echo "  Note: the simulator covers identity policies (managed + inline + boundary). The account's only SCP layer is the"
  echo "  organization root; it can only remove permissions, never add them."
  say "D-1 result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && exit 0 || exit 1
fi

# =================================================================================== STATE + RECONCILIATION
LOC=$(rd 'NoSuchBucket' s3api get-bucket-location --bucket "$BUCKET"); [[ -n "$LOC" ]] || die "Bucket $BUCKET not found"
[[ "$(jq -r '.LocationConstraint // empty' <<<"$LOC")" == "$REGION" ]] || die "Bucket is not in $REGION"
TDESC=$(rd 'ResourceNotFoundException' dynamodb describe-table --table-name "$TABLE"); [[ -n "$TDESC" ]] || die "Table $TABLE not found"
[[ "$(jq -r '.Table.KeySchema|map(.AttributeName+":"+.KeyType)|join(",")' <<<"$TDESC")" == "enquiryId:HASH" ]] || die "Table key is not enquiryId"
ok "Bucket and table found (contents are not read)"

if [[ -s "$JOURNAL" ]]; then
  OPEN=$(jq -sc 'group_by(.id) | map(select((map(.phase) | (index("intent") != null) and (index("confirmed") == null) and (index("recovered") == null) and (index("aborted") == null) and (index("failed") == null)))) | map(.[0])' "$JOURNAL")
  if [[ "$OPEN" != "[]" ]]; then
    say "Reconciling an interrupted run"
    while IFS= read -r e; do
      t=$(jq -r .target <<<"$e"); i=$(jq -r .id <<<"$e"); b=$(jq -c .before <<<"$e"); a=$(jq -c .after <<<"$e"); m=$(jq -r .mode <<<"$e"); now=$(cur "$t")
      if [[ "$t" == stack ]]; then
        st=$(jq -r '.StackStatus // "ABSENT"' <<<"$now")
        case "$st" in
          CREATE_COMPLETE|UPDATE_COMPLETE) jw recovered "$i" stack "$b" "$now" "$(jq -r .StackId <<<"$now")" "$m"; ok "stack: deployment had completed; recorded";;
          ABSENT) [[ "$m" == rollback ]] && { jw recovered "$i" stack "$b" null "" "$m"; ok "stack: deletion had completed; recorded"; } || { jw aborted "$i" stack "$b" "$a" "" "$m"; ok "stack: never created; recorded"; };;
          *_IN_PROGRESS) die "Stack $STACK is $st (an earlier run is still being processed by AWS). Wait a few minutes and run again.";;
          *) jw failed "$i" stack "$b" "$now" "$(jq -r .StackId <<<"$now")" "$m"; die "Stack $STACK is $st. It is never deleted automatically; send this output to Claude.";;
        esac; continue
      fi
      if { [[ "$a" == null && "$now" == null ]] || { [[ "$a" != null ]] && has "$now" "$a"; }; }; then
        jw recovered "$i" "$t" "$b" "$a" "$(identity_of "$t" "$now")" "$m"; ok "$t: change had completed; recorded as done"
      elif [[ "$(canon "$now")" == "$(canon "$b")" ]]; then
        jw aborted "$i" "$t" "$b" "$a" "" "$m"; ok "$t: change never happened; recorded as not done"
      else die "$t is neither its previous nor its intended value (current: $now). Manual review needed before anything else."; fi
    done < <(jq -c '.[]' <<<"$OPEN")
  fi
fi
CONFIRMED() { [[ -f "$JOURNAL" ]] && jq -se --arg t "$1" '[.[] | select(.target==$t and (.phase=="confirmed" or .phase=="recovered") and .mode=="apply")] | length > 0' "$JOURNAL" >/dev/null 2>&1; }
IDENT() { jq -sr --arg t "$1" '[.[] | select(.target==$t and (.phase=="confirmed" or .phase=="recovered") and .mode=="apply")] | last | .ident // ""' "$JOURNAL" 2>/dev/null; }

# Current state (fail closed)
P_NOW=$(cur pab); O_NOW=$(cur ownership); E_NOW=$(cur encryption); V_NOW=$(cur versioning)
L_NOW=$(cur lifecycle); C_NOW=$(cur cors); POL_NOW=$(cur policy); NOTIF_NOW=$(cur notification)
ENC_ALG=$(jq -r '.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm // empty' <<<"$E_NOW")
POLRAW=$(rd 'NoSuchBucketPolicy' s3api get-bucket-policy --bucket "$BUCKET"); POL_BEFORE=$( [[ -n "$POLRAW" ]] && echo "$POL_NOW" || echo null )
TTL=$(rd 'ResourceNotFoundException' dynamodb describe-time-to-live --table-name "$TABLE")
STK=$(cur stack); STACK_STATUS=$(jq -r '.StackStatus // empty' <<<"$STK")
OIDC=$(rd 'NoSuchEntity' iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN")
ROLE_U=$(rd 'NoSuchEntity' iam get-role --role-name "$UPLOAD_ROLE")
ROLE_S=$(rd 'NoSuchEntity' iam get-role --role-name "$SCAN_ROLE")
BUDG=$(rd 'NotFoundException' budgets describe-budget --account-id "$ACCOUNT" --budget-name "$BUDGET")
PLANS=$(rd '' guardduty list-malware-protection-plans)
TRAILS=$(rd '' cloudtrail describe-trails --include-shadow-trails)
ANALYZERS=$(rd '' accessanalyzer list-analyzers --type ACCOUNT)
GSI_NOW=$(jq -c '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | {k:[.KeySchema[]|.AttributeName+":"+.KeyType], p:.Projection.ProjectionType}]' <<<"$TDESC")
stack_out() { local d; d=$(rd 'ValidationError~does not exist' cloudformation describe-stacks --stack-name "$STACK"); jq -r --arg k "$1" '.Stacks[0].Outputs[]? | select(.OutputKey==$k) | .OutputValue' <<<"${d:-null}"; }
stack_res() { local d; [[ -z "$STACK_STATUS" ]] && return 0; d=$(rd 'ValidationError~does not exist' cloudformation describe-stack-resources --stack-name "$STACK" --logical-resource-id "$1"); jq -r '.StackResources[0].PhysicalResourceId // empty' <<<"${d:-null}"; }

# Desired Gate A values (no rule here deletes anything)
# Existing lifecycle rules that reach preview/, classified. Gate A NEVER writes the bucket's lifecycle configuration.
#   deletes-current: Expiration with Days or Date (ExpiredObjectDeleteMarker alone, true or false, deletes no file data)
LC_PREVIEW=$(jq -c --arg p "$PREFIX/" '[.Rules[] | (.Filter.Prefix // .Filter.And.Prefix // .Prefix // "") as $rp
   | select(($p|startswith($rp)) or ($rp|startswith($p)))
   | . + {_scope: (if $rp == "" then "whole bucket" else $rp end),
          _filtered: ([.Filter.Tag, .Filter.And.Tags, .Filter.ObjectSizeGreaterThan, .Filter.And.ObjectSizeGreaterThan, .Filter.ObjectSizeLessThan, .Filter.And.ObjectSizeLessThan] | map(select(. != null)) | length > 0),
          _cls: (if .Status != "Enabled" then "disabled (inactive)"
                 elif ((.Expiration.Days // .Expiration.Date) != null) then "DELETES CURRENT FILES"
                 elif .NoncurrentVersionExpiration != null then "deletes old versions only"
                 else "deletes no file data" end)}]' <<<"$L_NOW")
LC_DESTRUCTIVE=$(jq -c '[.[] | select(._cls=="DELETES CURRENT FILES") | (.ID // "no-id")]' <<<"$LC_PREVIEW")
LC_OLDVER=$(jq -c '[.[] | select(._cls=="deletes old versions only") | del(._scope, ._filtered, ._cls)] | sort_by(.ID // "")' <<<"$LC_PREVIEW")
LC_FPRINT=$(jq -cS . <<<"$LC_OLDVER" | sha256sum | cut -c1-16)   # exact form, unchanged since v3.1 (approvals stay valid)
LC_ABORT=$(jq -c '[.[] | select(.Status=="Enabled" and (._filtered|not) and ((.AbortIncompleteMultipartUpload.DaysAfterInitiation // 999) <= 7)) | (.ID // "no-id")]' <<<"$LC_PREVIEW")
NEED_ACK=0
ACKED() { [[ -f "$JOURNAL" ]] && jq -se --arg f "$LC_FPRINT" '[.[] | select(.target=="lifecycle-approval" and .phase=="approved" and .mode=="apply" and .ident==$f)] | length > 0' "$JOURNAL" >/dev/null 2>&1; }
OUR_CORS=$(jq -nc '[{ID:"ricarti-preview-uploads",AllowedMethods:["PUT"],AllowedHeaders:["content-type"],ExposeHeaders:["ETag"],MaxAgeSeconds:3000,
 AllowedOrigins:["https://ricarti-drywall-website-*-ricarti.vercel.app"]}]')
OUR_STMTS=$(jq -nc --arg b "$BUCKET" --arg p "$PREFIX" --arg s "$SCAN_ROLE_ARN" --arg k "$SCAN_TAG" '[
 {Sid:"RicartiGateAPreviewTlsOnly",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{Bool:{"aws:SecureTransport":"false"}}},
 {Sid:"RicartiGateAPreviewDownloadOnlyWhenClean",Effect:"Deny",Principal:"*",Action:["s3:GetObject","s3:GetObjectVersion"],Resource:"arn:aws:s3:::\($b)/\($p)/*",
  Condition:{StringNotEquals:{"s3:ExistingObjectTag/\($k)":"NO_THREATS_FOUND"},ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"RicartiGateAPreviewOnlyScannerTags",Effect:"Deny",Principal:"*",
  Action:["s3:PutObjectTagging","s3:PutObjectVersionTagging","s3:DeleteObjectTagging","s3:DeleteObjectVersionTagging"],
  Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"RicartiGateAPreviewNoScanTagOnWrite",Effect:"Deny",Principal:"*",Action:"s3:PutObject",Resource:"arn:aws:s3:::\($b)/\($p)/*",
  Condition:{"ForAnyValue:StringEquals":{"s3:RequestObjectTagKeys":[$k]},ArnNotEquals:{"aws:PrincipalArn":$s}}}]')
OUR_STMTS=$(jq -c "[.[] | $NJ]" <<<"$OUR_STMTS")

# ============================================================================== BUCKET-WIDE SAFETY CHECKS
bucket_safety() {
  say "Existing bucket-wide settings that could affect Preview isolation or existing data"
  local bad=0 d
  # Lifecycle rules that reach preview/ (read only; never rewritten)
  while IFS= read -r d; do echo "    lifecycle: $d"; done < <(jq -r '.[] | "\(.ID // "no-id") [\(._scope)\(if ._filtered then ", tag/size filter" else "" end)] \(._cls)\(if .AbortIncompleteMultipartUpload then "; aborts unfinished uploads after \(.AbortIncompleteMultipartUpload.DaysAfterInitiation) day(s)" else "" end)\(if .Expiration.ExpiredObjectDeleteMarker == true then "; removes orphan delete markers (no file data)" else "" end)\(if .NoncurrentVersionExpiration then "; old versions removed \(.NoncurrentVersionExpiration.NoncurrentDays) days after replacement" else "" end)"' <<<"$LC_PREVIEW")
  [[ "$LC_DESTRUCTIVE" == "[]" ]] && ok "No lifecycle rule deletes current files in $PREFIX/" || { warn "Lifecycle rule(s) delete current files in $PREFIX/: $LC_DESTRUCTIVE"; bad=1; }
  [[ "$LC_ABORT" != "[]" ]] && ok "Unfinished uploads in $PREFIX/ cleaned up by existing rule(s) $LC_ABORT (kept as is)" \
    || { warn "No enabled rule aborts unfinished uploads in $PREFIX/ within 7 days (Gate A does not write lifecycle rules)"; bad=1; }
  if [[ "$LC_OLDVER" != "[]" ]]; then
    if ACKED; then ok "Old-version rule(s) $(jq -c '[.[].ID]' <<<"$LC_OLDVER") kept, approved by you (fingerprint $LC_FPRINT, unchanged since approval)"
    elif [[ "$MODE" == verify ]]; then warn "Old-version rule(s) $(jq -c '[.[].ID]' <<<"$LC_OLDVER") not approved, or changed since approval (fingerprint now $LC_FPRINT)"; bad=1
    else NEED_ACK=1; warn "Existing rule(s) $(jq -c '[.[].ID]' <<<"$LC_OLDVER") permanently delete OLD versions in $PREFIX/ (current files never). Kept unchanged; your approval is asked at apply."; fi
  fi
  # Preview folder content (count only; names are never printed)
  d=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$PREFIX/" | jq '[(.Versions // [])[], (.DeleteMarkers // [])[]] | length')
  ok "Preview folder $PREFIX/ currently holds $d version(s)/delete marker(s); nothing outside $PREFIX/ is used"
  # Bucket policy statements (not ours) that ALLOW anyone outside this account
  d=$(jq -c --arg a "$ACCOUNT" '[.Statement[] | select((.Sid // "")|startswith("RicartiGateA")|not) | select(.Effect=="Allow")
       | select((.Principal=="*") or (.Principal.AWS? // "" | tostring | test($a)|not)) | (.Sid // "no-sid")]' <<<"$POL_NOW")
  [[ "$d" == "[]" ]] && ok "No existing bucket policy statement grants access outside the account" || { warn "Policy statements grant outside access: $d"; bad=1; }
  # CORS rules (not ours) allowing writes from any origin
  d=$(jq -c '[.CORSRules[] | select((.ID // "") != "ricarti-preview-uploads") | select((.AllowedMethods|index("PUT") or index("POST") or index("DELETE")) and (.AllowedOrigins|index("*"))) | (.ID // "no-id")]' <<<"$C_NOW")
  [[ "$d" == "[]" ]] && ok "No existing CORS rule allows writes from any website" || { warn "CORS rule(s) allow writes from anywhere: $d"; bad=1; }
  # Replication copies files elsewhere
  d=$(rd 'ReplicationConfigurationNotFoundError' s3api get-bucket-replication --bucket "$BUCKET")
  [[ -z "$d" ]] && ok "No replication (files are not copied elsewhere)" || { warn "Bucket replication is configured"; bad=1; }
  # Access points could carry their own policies
  d=$(rd '' s3control list-access-points --account-id "$ACCOUNT" --bucket "$BUCKET" | jq -c '[.AccessPointList[]?.Name]')
  [[ "$d" == "[]" ]] && ok "No access points on the bucket" || { warn "Access points exist: $d"; bad=1; }
  # Event notifications to other systems would see Preview file names
  d=$(jq -c '[(.LambdaFunctionConfigurations // [])[], (.QueueConfigurations // [])[], (.TopicConfigurations // [])[] | (.Id // "no-id")]' <<<"$NOTIF_NOW")
  [[ "$d" == "[]" ]] && ok "No Lambda/SQS/SNS notifications" || warn "Existing event notifications (review only): $d"
  # Object Lock would block test cleanup
  d=$(rd 'ObjectLockConfigurationNotFoundError' s3api get-object-lock-configuration --bucket "$BUCKET")
  [[ -z "$d" ]] && ok "No Object Lock" || warn "Object Lock is configured: synthetic test files may not be deletable"
  # Inventory exports list file names to another bucket
  d=$(rd '' s3api list-bucket-inventory-configurations --bucket "$BUCKET" | jq -c '[.InventoryConfigurationList[]?.Id]')
  [[ "$d" == "[]" ]] && ok "No inventory exports" || warn "Inventory exports exist (review only): $d"
  # Account-level public access block
  d=$(rd 'NoSuchPublicAccessBlockConfiguration' s3control get-public-access-block --account-id "$ACCOUNT" | jq -c '.PublicAccessBlockConfiguration // null')
  [[ "$d" != null ]] && jq -e '[.[]]|all' <<<"$d" >/dev/null && ok "Account-level public access block: all on" || warn "Account-level public access block not fully on. Not changed by Gate A (separate approval item); the bucket-level block protects this bucket"
  return $bad
}

# =================================================================================== ROLE PERMISSION CHECKS
role_checks() {   # every permission source of both roles + simulation of the effective result
  local FAILS_R=0
  rchk() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS_R=$((FAILS_R+1)); fi; }
  for r in "$UPLOAD_ROLE" "$SCAN_ROLE"; do
    rchk "$r: no managed policies attached" "$(rd '' iam list-attached-role-policies --role-name "$r" | jq -r '.AttachedPolicies|length==0')"
    rchk "$r: no permissions boundary" "$(rd '' iam get-role --role-name "$r" | jq -r '.Role.PermissionsBoundary == null')"
    rchk "$r: no instance profiles" "$(rd '' iam list-instance-profiles-for-role --role-name "$r" | jq -r '.InstanceProfiles|length==0')"
  done
  rchk "$UPLOAD_ROLE: exactly one inline policy (uploads-least-privilege)" "$(rd '' iam list-role-policies --role-name "$UPLOAD_ROLE" | jq -r '.PolicyNames==["uploads-least-privilege"]')"
  rchk "$SCAN_ROLE: exactly one inline policy (scan-upload-folder)" "$(rd '' iam list-role-policies --role-name "$SCAN_ROLE" | jq -r '.PolicyNames==["scan-upload-folder"]')"
  rchk "$SCAN_ROLE: trusted only by GuardDuty malware protection" "$(jq -r '.Role.AssumeRolePolicyDocument.Statement | length==1 and .[0].Principal.Service=="malware-protection-plan.guardduty.amazonaws.com"' <<<"$ROLE_S")"
  rchk "$UPLOAD_ROLE: trusted only by this project's Preview (exact aud + sub)" "$(jq -r --arg h "$OIDC_HOST" --arg a "$EXPECT_AUD" --arg s "$EXPECT_SUB" --arg o "$OIDC_ARN" '
      .Role.AssumeRolePolicyDocument.Statement as $st | ($st|length)==1 and $st[0].Principal.Federated==$o and ($st[0].Condition|keys)==["StringEquals"]
      and $st[0].Condition.StringEquals[$h+":aud"]==$a and $st[0].Condition.StringEquals[$h+":sub"]==$s' <<<"$ROLE_U")"
  # Effective = all inline policies of the role (the only permission source, proven above) + the bucket's Gate A denies
  local deny; local -a all_u=() all_s=()
  mapfile -t all_u < <(for n in $(rd '' iam list-role-policies --role-name "$UPLOAD_ROLE" | jq -r '.PolicyNames[]'); do rd '' iam get-role-policy --role-name "$UPLOAD_ROLE" --policy-name "$n" | jq -c .PolicyDocument; done)
  mapfile -t all_s < <(for n in $(rd '' iam list-role-policies --role-name "$SCAN_ROLE" | jq -r '.PolicyNames[]'); do rd '' iam get-role-policy --role-name "$SCAN_ROLE" --policy-name "$n" | jq -c .PolicyDocument; done)
  deny=$(jq -c '{Version:"2012-10-17", Statement:[.[] | del(.Principal)]}' <<<"$OUR_STMTS")   # Principal "*": applies to every caller
  local obj="arn:aws:s3:::${BUCKET}/${PREFIX}/RD-000000-SIM00/01-x.pdf"
  sim() {  # sim WHO ACTION RESOURCE [EXISTING_TAG] [REQUEST_TAG_KEY]
    local arn ctx; local -a pol; if [[ "$1" == u ]]; then pol=("${all_u[@]}"); arn="$UPLOAD_ROLE_ARN"; else pol=("${all_s[@]}"); arn="$SCAN_ROLE_ARN"; fi
    ctx=$(jq -nc --arg p "$arn" --arg t "${4:-}" --arg k "${5:-}" '[{ContextKeyName:"aws:PrincipalArn",ContextKeyValues:[$p],ContextKeyType:"string"},
      {ContextKeyName:"aws:SecureTransport",ContextKeyValues:["true"],ContextKeyType:"boolean"}]
      + (if $t=="" then [] else [{ContextKeyName:"s3:ExistingObjectTag/GuardDutyMalwareScanStatus",ContextKeyValues:[$t],ContextKeyType:"string"}] end)
      + (if $k=="" then [] else [{ContextKeyName:"s3:RequestObjectTagKeys",ContextKeyValues:[$k],ContextKeyType:"stringList"}] end)')
    rd '' iam simulate-custom-policy --policy-input-list "${pol[@]}" "$deny" --action-names "$2" --resource-arns "$3" --context-entries "$ctx" \
      | jq -r '.EvaluationResults[0].EvalDecision'
  }
  local got
  while IFS='|' read -r label who action res etag rkey want; do
    got=$(sim "$who" "$action" "${res//OBJ/$obj}" "$etag" "$rkey"); rchk "$label (got $got)" "$( [[ "$got" == "$want" ]] && echo true || echo false)"
  done <<EOF
Upload role can upload (PutObject / multipart parts) to $PREFIX/|u|s3:PutObject|OBJ|||allowed
Upload role cannot read an unscanned file|u|s3:GetObject|OBJ|||explicitDeny
Upload role cannot read an infected file|u|s3:GetObject|OBJ|THREATS_FOUND||explicitDeny
Upload role cannot read an unscanned or infected old version|u|s3:GetObjectVersion|OBJ|THREATS_FOUND||explicitDeny
Upload role can read a file scanned clean (post-scan check)|u|s3:GetObject|OBJ|NO_THREATS_FOUND||allowed
Upload role cannot write a scan tag on upload, copy or multipart start|u|s3:PutObject|OBJ||$SCAN_TAG|explicitDeny
Upload role cannot set tags on a file|u|s3:PutObjectTagging|OBJ|||explicitDeny
Upload role cannot set tags on a file version|u|s3:PutObjectVersionTagging|OBJ|||explicitDeny
Upload role cannot remove tags|u|s3:DeleteObjectTagging|OBJ|||explicitDeny
Upload role cannot remove version tags|u|s3:DeleteObjectVersionTagging|OBJ|||explicitDeny
Upload role cannot delete old versions|u|s3:DeleteObjectVersion|OBJ|||implicitDeny
Upload role cannot list the bucket|u|s3:ListBucket|arn:aws:s3:::$BUCKET|||implicitDeny
Upload role cannot write the production folder|u|s3:PutObject|arn:aws:s3:::$BUCKET/pending/x|||implicitDeny
Upload role cannot read other documents|u|s3:GetObject|arn:aws:s3:::$BUCKET/other/x|NO_THREATS_FOUND||implicitDeny
Upload role cannot change bucket settings|u|s3:PutBucketPolicy|arn:aws:s3:::$BUCKET|||implicitDeny
Upload role cannot scan the table|u|dynamodb:Scan|arn:aws:dynamodb:$REGION:$ACCOUNT:table/$TABLE|||implicitDeny
Upload role cannot delete table records|u|dynamodb:DeleteItem|arn:aws:dynamodb:$REGION:$ACCOUNT:table/$TABLE|||implicitDeny
Scanner can read an unscanned upload|s|s3:GetObject|OBJ|||allowed
Scanner can read an unscanned version|s|s3:GetObjectVersion|OBJ|||allowed
Scanner can write the scan tag|s|s3:PutObjectTagging|OBJ|||allowed
Scanner can manage the bucket event notification|s|s3:PutBucketNotification|arn:aws:s3:::$BUCKET|||allowed
Scanner can read its EventBridge rule|s|events:DescribeRule|arn:aws:events:$REGION:$ACCOUNT:rule/DO-NOT-DELETE-AmazonGuardDutyMalwareProtectionS3x|||allowed
Scanner cannot read outside $PREFIX/|s|s3:GetObject|arn:aws:s3:::$BUCKET/other/x|||implicitDeny
Scanner cannot delete files|s|s3:DeleteObject|OBJ|||implicitDeny
EOF
  return $FAILS_R
}

# ================================================================================================ VERIFY
if [[ "$MODE" == verify ]]; then
  say "VERIFY (read-only; no file or record is touched)"
  FAILS=0; chk() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS=$((FAILS+1)); fi; }
  is() { [[ "$1" == "$2" ]] && echo true || echo false; }
  chk "Public-access block: all 4 on" "$(jq -r '. != null and ([.[]] | all)' <<<"$P_NOW")"
  chk "ACLs disabled (BucketOwnerEnforced)" "$(is "$(jq -r '.Rules[0].ObjectOwnership // empty' <<<"$O_NOW")" BucketOwnerEnforced)"
  chk "Default encryption SSE-S3" "$(is "$ENC_ALG" AES256)"
  chk "Versioning Enabled" "$(is "$(jq -r .Status <<<"$V_NOW")" Enabled)"
  chk "Lifecycle configuration: no rule written by Gate A (existing rules untouched)" "$(jq -r '[.Rules[] | select((.ID // "")|startswith("ricarti-preview-"))] | length == 0' <<<"$L_NOW")"
  chk "CORS: Preview upload rule present exactly" "$(jq -r --argjson o "$OUR_CORS" '[.CORSRules[] | select(. == $o[0])] | length == 1' <<<"$C_NOW")"
  chk "Bucket policy: the 4 Gate A statements present exactly" "$(jq -r --argjson o "$OUR_STMTS" '. as $d | [$o[] | select(. as $x | ($d.Statement|index([$x])))] | length == 4' <<<"$POL_NOW")"
  chk "Table TTL NOT enabled (deferred until data safety is established)" "$(jq -r '(.TimeToLiveDescription.TimeToLiveStatus // "DISABLED") | test("DISABLED")' <<<"${TTL:-null}")"
  GSI_FULL=$(jq -c '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | {k:[.KeySchema[]|.AttributeName+":"+.KeyType], p:.Projection.ProjectionType, s:.IndexStatus}]' <<<"$TDESC")
  chk "Index gsi1: gsi1pk HASH / gsi1sk RANGE, projection ALL, ACTIVE" "$(is "$GSI_FULL" '[{"k":["gsi1pk:HASH","gsi1sk:RANGE"],"p":"ALL","s":"ACTIVE"}]')"
  chk "Index attributes are strings" "$(is "$(jq -c '[.Table.AttributeDefinitions[] | select(.AttributeName|test("^gsi1")) | .AttributeName+":"+.AttributeType] | sort' <<<"$TDESC")" '["gsi1pk:S","gsi1sk:S"]')"
  PITR=$(rd '' dynamodb describe-continuous-backups --table-name "$TABLE")
  chk "Point-in-time recovery still on" "$(is "$(jq -r .ContinuousBackupsDescription.PointInTimeRecoveryDescription.PointInTimeRecoveryStatus <<<"$PITR")" ENABLED)"
  chk "Deletion protection still on" "$(jq -r '.Table.DeletionProtectionEnabled == true' <<<"$TDESC")"
  chk "Stack complete and created by this script" "$( [[ "$STACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ && "$(jq -r .StackId <<<"$STK")" == "$(IDENT stack)" ]] && echo true || echo false)"
  chk "OIDC provider: issuer $OIDC_HOST, audience $EXPECT_AUD" "$(jq -r --arg u "$OIDC_HOST" --arg a "$EXPECT_AUD" '. != null and .Url == $u and ([.ClientIDList[]] | index($a) != null)' <<<"${OIDC:-null}")"
  PLANID=$(stack_out MalwareProtectionPlanId); MP=""
  [[ -n "$PLANID" ]] && MP=$(rd 'ResourceNotFoundException' guardduty get-malware-protection-plan --malware-protection-plan-id "$PLANID")
  chk "Malware plan ACTIVE on $PREFIX/ only, tagging on, scanner role" "$(jq -r --arg r "$SCAN_ROLE_ARN" --arg p "$PREFIX/" --arg b "$BUCKET" '
      . != null and .Status == "ACTIVE" and .ProtectedResource.S3Bucket.BucketName == $b and .ProtectedResource.S3Bucket.ObjectPrefixes == [$p]
      and .Actions.Tagging.Status == "ENABLED" and .Role == $r' <<<"${MP:-null}")"
  BN=$(rd 'NotFoundException' budgets describe-notifications-for-budget --account-id "$ACCOUNT" --budget-name "$BUDGET")
  # AWS returns thresholds as decimals (5.0); compare as numbers, not text
  chk "Budget alerts at 5, 10, 20 actual and 20 forecast" "$(jq -r '. != null and ([.Notifications[] | [.NotificationType, (.Threshold|tonumber), .ComparisonOperator, (.ThresholdType // "PERCENTAGE")]] | sort)
      == [["ACTUAL",5,"GREATER_THAN","ABSOLUTE_VALUE"],["ACTUAL",10,"GREATER_THAN","ABSOLUTE_VALUE"],["ACTUAL",20,"GREATER_THAN","ABSOLUTE_VALUE"],["FORECASTED",20,"GREATER_THAN","ABSOLUTE_VALUE"]]' <<<"${BN:-null}")"
  chk "Audit trail logging (multi-region)" "$(jq -r '.IsLogging' <<<"$(cur trail-logging)")"
  chk "Access Analyzer active" "$(jq -r '[.analyzers[] | select(.status=="ACTIVE")] | length > 0' <<<"$ANALYZERS")"
  bucket_safety || chk "Existing bucket-wide settings safe for Preview" false
  say "Role permissions: every source checked, effective result simulated"
  if [[ -n "$ROLE_U" && -n "$ROLE_S" ]]; then role_checks || FAILS=$((FAILS+$?)); else chk "Roles exist" false; fi
  say "Vercel token claims the trust policy expects (Claude compares them with the live Preview token)"
  echo "    iss = https://${OIDC_HOST}    aud = ${EXPECT_AUD}    sub = ${EXPECT_SUB}"
  say "Result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && { echo "Gate A verified."; exit 0; } || exit 1
fi

# ============================================================================================= SCAN-TEST
if [[ "$MODE" == scan-test ]]; then
  say "ACTIVE test with 2 synthetic files (always removed, even if a test fails)"
  [[ "$STACK_STATUS" =~ _COMPLETE$ && "$(jq -r .StackId <<<"$STK")" == "$(IDENT stack)" ]] || die "Run apply and verify first"
  TP="${PREFIX}/RD-000000-T$(date +%s)${RANDOM}/"; FAILS=0
  read -r -p "Type TEST to upload a synthetic clean file and the harmless EICAR test string to ${TP}: " A; [[ "$A" == TEST ]] || die "Cancelled"
  cleanup_test() {   # removes every version and delete marker under the unique test folder; reports any failure
    local v resp errs left
    v=$(aws s3api list-object-versions --bucket "$BUCKET" --prefix "$TP" --output json 2>"$ERRF" | jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}]') \
      || { printf '  %s[CLEANUP FAILED]%s cannot list %s: %s\n' "$R" "$N" "$TP" "$(head -c 200 "$ERRF")"; return 1; }
    if [[ "$v" != "[]" ]]; then
      resp=$(aws s3api delete-objects --bucket "$BUCKET" --delete "{\"Objects\":$v}" --output json 2>"$ERRF") \
        || { printf '  %s[CLEANUP FAILED]%s %s\n' "$R" "$N" "$(head -c 200 "$ERRF")"; return 1; }
      errs=$(jq -c '[.Errors[]? | {Key, VersionId, Code}]' <<<"$resp")
      [[ "$errs" == "[]" ]] || { printf '  %s[CLEANUP FAILED]%s %s\n' "$R" "$N" "$errs"; return 1; }
    fi
    left=$(aws s3api list-object-versions --bucket "$BUCKET" --prefix "$TP" --output json 2>/dev/null | jq '[(.Versions // [])[], (.DeleteMarkers // [])[]] | length')
    [[ "$left" == 0 ]] && ok "Synthetic test folder $TP fully removed ($(jq length <<<"$v") version(s) deleted, each confirmed)" \
      || { printf '  %s[CLEANUP FAILED]%s %s item(s) remain in %s\n' "$R" "$N" "$left" "$TP"; return 1; }
  }
  CLEANUP+=("cleanup_test")
  printf 'Ricarti Gate A synthetic clean file\n' >"$WORK/clean.txt"
  printf '%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' >"$WORK/eicar.txt"
  wr s3api put-object --bucket "$BUCKET" --key "${TP}00-clean.txt" --body "$WORK/clean.txt" >/dev/null
  wr s3api put-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" --body "$WORK/eicar.txt" >/dev/null
  tag() { rd '' s3api get-object-tagging --bucket "$BUCKET" --key "$1" | jq -r --arg k "$SCAN_TAG" '.TagSet[]? | select(.Key==$k) | .Value'; }
  C=""; E=""; for i in $(seq 1 30); do C=$(tag "${TP}00-clean.txt"); E=$(tag "${TP}01-eicar.txt"); [[ -n "$C" && -n "$E" ]] && break; sleep 10; done
  t() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS=$((FAILS+1)); fi; }
  denied() { aws "$@" >/dev/null 2>"$ERRF" && echo false || { grep -q AccessDenied "$ERRF" && echo true || { echo "unexpected: $(head -c 150 "$ERRF")" >&2; echo false; }; }; }
  t "Clean file tagged NO_THREATS_FOUND (got ${C:-none})" "$( [[ "$C" == NO_THREATS_FOUND ]] && echo true || echo false)"
  t "Test virus tagged THREATS_FOUND (got ${E:-none})" "$( [[ "$E" == THREATS_FOUND ]] && echo true || echo false)"
  EV=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "${TP}01-eicar.txt" | jq -r '.Versions[0].VersionId // "null"')
  t "Infected file cannot be downloaded" "$(denied s3api get-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" "$WORK/x")"
  t "Infected file version cannot be downloaded" "$(denied s3api get-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" --version-id "$EV" "$WORK/x")"
  t "Upload with a forged clean tag is refused" "$(denied s3api put-object --bucket "$BUCKET" --key "${TP}02-forged.txt" --body "$WORK/eicar.txt" --tagging "${SCAN_TAG}=NO_THREATS_FOUND")"
  t "Copy with a forged clean tag is refused" "$(denied s3api copy-object --bucket "$BUCKET" --key "${TP}03-copy.txt" --copy-source "${BUCKET}/${TP}00-clean.txt" --tagging-directive REPLACE --tagging "${SCAN_TAG}=NO_THREATS_FOUND")"
  t "Multipart upload with a forged clean tag is refused" "$(denied s3api create-multipart-upload --bucket "$BUCKET" --key "${TP}04-mpu.txt" --tagging "${SCAN_TAG}=NO_THREATS_FOUND")"
  t "Re-tagging the infected file as clean is refused" "$(denied s3api put-object-tagging --bucket "$BUCKET" --key "${TP}01-eicar.txt" --tagging "TagSet=[{Key=${SCAN_TAG},Value=NO_THREATS_FOUND}]")"
  t "Re-tagging the infected version as clean is refused" "$(denied s3api put-object-tagging --bucket "$BUCKET" --key "${TP}01-eicar.txt" --version-id "$EV" --tagging "TagSet=[{Key=${SCAN_TAG},Value=NO_THREATS_FOUND}]")"
  t "Removing the infected tag is refused" "$(denied s3api delete-object-tagging --bucket "$BUCKET" --key "${TP}01-eicar.txt")"
  rm -f "$WORK/eicar.txt" "$WORK/clean.txt" "$WORK/x"
  CLEANUP=(); cleanup_test || FAILS=$((FAILS+1))
  say "Result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && exit 0 || exit 1
fi

# ============================================================================================== ROLLBACK
if [[ "$MODE" == rollback ]]; then
  say "ROLLBACK — reverse only confirmed Gate A changes, after identity and drift checks"
  [[ -s "$JOURNAL" ]] || die "No recorded Gate A changes"
  APPLIED=$(jq -sc '[.[] | select(.mode=="apply" and (.phase=="confirmed" or .phase=="recovered"))] | group_by(.target) | map(last) | sort_by(.seq) | reverse' "$JOURNAL")
  [[ "$APPLIED" != "[]" ]] || die "No confirmed Gate A changes to reverse"
  echo "  First set RD_UPLOADS_ENABLED=false in Vercel (Preview) and redeploy, so no upload is in progress."
  read -r -p "Type ROLLBACK to continue: " A; [[ "$A" == ROLLBACK ]] || die "Cancelled"
  # Quarantine guard: while preview/ holds any file or version, the deny statements stay (removing them could expose files)
  PV=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$PREFIX/" --max-items 1 | jq '[(.Versions // [])[], (.DeleteMarkers // [])[]] | length')
  KEPT=0; keep() { warn "KEPT: $1"; KEPT=$((KEPT+1)); }
  minus_added() {   # entries of $1 that Gate A added (in $3 but not in $2); compared in AWS-normalized form, originals returned
    local b a; b=$(jq -c "[.[] | $NJ]" <<<"${2:-[]}"); a=$(jq -c "[.[] | $NJ]" <<<"${3:-[]}")
    jq -c --argjson b "$b" --argjson a "$a" "def nj: walk(if type==\"array\" and length==1 and (.[0]|type) != \"object\" then .[0] else . end);
      ([\$a[] | select(. as \$x | (\$b | index([\$x])) | not)]) as \$added | [.[] | select((nj) as \$x | (\$added | index([\$x])) | not)]" <<<"$1"; }
  while IFS= read -r e; do
    T=$(jq -r .target <<<"$e"); BEF=$(jq -c .before <<<"$e"); AFT=$(jq -c .after <<<"$e"); IDN=$(jq -r .ident <<<"$e")
    [[ "$T" == stack-update ]] && continue
    NOW=$(cur "$T")
    case "$T" in
      stack)
        [[ "$NOW" == null ]] && { ok "stack already gone"; continue; }
        [[ "$(jq -r .StackId <<<"$NOW")" == "$IDN" ]] || { keep "stack $STACK is not the one Gate A created (different StackId); not touched"; continue; }
        DID=$(wr cloudformation detect-stack-drift --stack-name "$STACK" | jq -r .StackDriftDetectionId)
        for i in $(seq 1 30); do DS=$(rd '' cloudformation describe-stack-drift-detection-status --stack-drift-detection-id "$DID"); [[ "$(jq -r .DetectionStatus <<<"$DS")" != DETECTION_IN_PROGRESS ]] && break; sleep 5; done
        [[ "$(jq -r .StackDriftStatus <<<"$DS")" == IN_SYNC ]] || { keep "stack has drifted from its template ($(jq -r .StackDriftStatus <<<"$DS")); review before deleting"; continue; }
        mutate stack "Delete stack $STACK (upload role, scanner role, malware plan; OIDC provider/budget only if this stack created them)" "$NOW" null -- cloudformation delete-stack --stack-name "$STACK";;
      stack-update) : ;;
      policy)
        [[ "$PV" != 0 ]] && { keep "bucket policy deny statements: $PREFIX/ still holds files or versions; removing them could expose quarantined files"; continue; }
        CURL=$(jq -c '.Statement' <<<"$NOW"); NEWL=$(minus_added "$CURL" "$(jq -c '.Statement // []' <<<"$BEF")" "$(jq -c '.Statement // []' <<<"$AFT")")
        [[ "$(canon "$CURL")" == "$(canon "$NEWL")" ]] && { ok "policy: Gate A statements already gone"; continue; }
        if [[ "$NEWL" == "[]" ]]; then mutate policy "Remove bucket policy (it held only Gate A statements)" "$NOW" '{"Version":"2012-10-17","Statement":[]}' -- s3api delete-bucket-policy --bucket "$BUCKET"
        else NEWDOC=$(jq -c --argjson s "$NEWL" '.Statement=$s' <<<"$NOW"); mutate policy "Remove only the Gate A policy statements" "$NOW" "$NEWDOC" -- s3api put-bucket-policy --bucket "$BUCKET" --policy "$NEWDOC"; fi;;
      lifecycle|lifecycle-approval) ok "lifecycle: never changed by Gate A v3.1; nothing to reverse";;
      cors)
        F=CORSRules
        CURL=$(jq -c ".$F" <<<"$NOW"); NEWL=$(minus_added "$CURL" "$(jq -c ".$F // []" <<<"$BEF")" "$(jq -c ".$F // []" <<<"$AFT")")
        [[ "$(canon "$CURL")" == "$(canon "$NEWL")" ]] && { ok "$T: Gate A entries already gone"; continue; }
        [[ "$(canon "$NOW")" != "$(canon "$AFT")" ]] && warn "$T has other changes made after Gate A; those are kept"
        if [[ "$NEWL" == "[]" ]]; then
          mutate cors "Remove CORS (it held only the Gate A rule)" "$NOW" '{"CORSRules":[]}' -- s3api delete-bucket-cors --bucket "$BUCKET"
        else
          NEWDOC=$(jq -c --arg f "$F" --argjson l "$NEWL" '{($f): $l}' <<<'{}')
          mutate cors "Remove only the Gate A CORS rule" "$NOW" "$NEWDOC" -- s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "$NEWDOC"
        fi;;
      pab|ownership|encryption)
        keep "$T: protective setting left on (turning protection off is never automatic)";;
      versioning)
        keep "versioning left Enabled so that no object version is ever lost";;
      gsi1)
        [[ "$NOW" == null ]] && { ok "index gsi1 already gone"; continue; }
        mutate gsi1 "Delete index gsi1 (table records are not touched)" "$NOW" null -- dynamodb update-table --table-name "$TABLE" --global-secondary-index-updates '[{"Delete":{"IndexName":"gsi1"}}]';;
      trail-logging) : ;;
      trail)
        [[ "$NOW" == null ]] && { ok "trail already gone"; continue; }
        [[ "$(jq -r .TrailARN <<<"$NOW")" == "$IDN" ]] || { keep "trail is not the one Gate A created; not touched"; continue; }
        mutate trail "Delete trail $TRAIL (log files already written are kept)" "$NOW" null -- cloudtrail delete-trail --name "$TRAIL";;
      analyzer)
        [[ "$NOW" == null ]] && { ok "analyzer already gone"; continue; }
        [[ "$(jq -r .arn <<<"$NOW")" == "$IDN" ]] || { keep "analyzer is not the one Gate A created; not touched"; continue; }
        mutate analyzer "Delete analyzer $ANALYZER" "$NOW" null -- accessanalyzer delete-analyzer --analyzer-name "$ANALYZER";;
      notification)
        keep "bucket event notification: removed by AWS together with the malware plan if nothing else uses it";;
      logbucket|logbucket-*)
        [[ "$T" == logbucket ]] && keep "log bucket $LOGBUCKET holds the audit logs; delete it yourself when no longer needed";;
      *) keep "unrecognised journal target $T";;
    esac
  done < <(jq -c '.[]' <<<"$APPLIED")
  say "Rollback finished. $KEPT item(s) deliberately kept (listed above). Journal: $JOURNAL"
  exit 0
fi

# ============================================================================================ PLAN / APPLY
[[ "$MODE" == apply ]] && { read -r -p "Type APPLY to make the Gate A changes in account $ACCOUNT: " A; [[ "$A" == APPLY ]] || die "Cancelled"; }

say "Safety checks (stop on anything unexpected)"
if [[ -n "$STACK_STATUS" ]]; then
  [[ "$(jq -r .StackId <<<"$STK")" == "$(IDENT stack)" ]] || die "Stack $STACK ($STACK_STATUS) exists but was not created by this script. It is not touched; review it in CloudFormation."
  [[ "$STACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ ]] || die "Stack $STACK is $STACK_STATUS. It is never deleted automatically; send this output to Claude."
fi
[[ -z "$ROLE_U$ROLE_S" || -n "$STACK_STATUS" ]] || die "Role $UPLOAD_ROLE or $SCAN_ROLE exists outside the stack"
for p in $(jq -r '.MalwareProtectionPlans[]?.MalwareProtectionPlanId' <<<"$PLANS"); do
  BN=$(rd 'ResourceNotFoundException' guardduty get-malware-protection-plan --malware-protection-plan-id "$p" | jq -r '.ProtectedResource.S3Bucket.BucketName // empty')
  [[ "$BN" == "$BUCKET" && -z "$STACK_STATUS" ]] && die "A malware protection plan ($p) already protects this bucket"
done
[[ -z "$ENC_ALG" || "$ENC_ALG" == AES256 ]] || die "Bucket uses $ENC_ALG; the scanner has no KMS permission"
CREATE_OIDC=true; OIDC_PARAM=""
if [[ -n "$OIDC" ]]; then
  [[ "$(jq -r .Url <<<"$OIDC")" == "$OIDC_HOST" ]] || die "Existing OIDC provider has URL $(jq -r .Url <<<"$OIDC")"
  [[ "$(jq -r --arg a "$EXPECT_AUD" '[.ClientIDList[]]|index($a) != null' <<<"$OIDC")" == true ]] || die "Existing OIDC provider lacks audience $EXPECT_AUD"
  [[ "$(stack_res VercelOidcProvider)" == "$OIDC_ARN" ]] || { CREATE_OIDC=false; OIDC_PARAM="$OIDC_ARN"; ok "Existing Vercel OIDC provider (right issuer and audience) reused; never deleted"; }
fi
CREATE_BUDGET=true
if [[ -n "$BUDG" && -z "$(stack_res MonthlyBudget)" ]]; then CREATE_BUDGET=false; warn "Budget $BUDGET exists outside Gate A: left unchanged"; fi
[[ "$GSI_NOW" == "[]" || "$GSI_NOW" == '[{"k":["gsi1pk:HASH","gsi1sk:RANGE"],"p":"ALL"}]' ]] || die "Index gsi1 exists with a different schema: $GSI_NOW"
for s in $(jq -r '.[].Sid' <<<"$OUR_STMTS"); do
  HAVE=$(jq -c --arg s "$s" '[.Statement[]? | select(.Sid==$s)][0] // empty' <<<"$POL_NOW"); WANT=$(jq -c --arg s "$s" '.[] | select(.Sid==$s)' <<<"$OUR_STMTS")
  [[ -z "$HAVE" || "$(canon "$HAVE")" == "$(canon "$WANT")" ]] || die "Bucket policy statement $s exists with different content"
done
H=$(jq -c '[.CORSRules[] | select(.ID=="ricarti-preview-uploads")]' <<<"$C_NOW"); [[ "$H" == "[]" || "$(canon "$H")" == "$(canon "$OUR_CORS")" ]] || die "CORS rule ricarti-preview-uploads exists with different content"
bucket_safety || die "An existing bucket-wide setting could affect Preview isolation or existing data (marked [review] above)"
if [[ "$NEED_ACK" == 1 && "$MODE" == apply ]]; then
  say "Your approval: keep the existing old-version rule(s) on the whole bucket, including $PREFIX/"
  jq -r '.[] | "    \(.ID): old (replaced or deleted) versions are permanently removed \(.NoncurrentVersionExpiration.NoncurrentDays) days later; current files are never touched"' <<<"$LC_OLDVER"
  echo "    Gate A does not change this rule. If it is changed later, verify fails until you approve again."
  read -r -p "Type KEEP to approve keeping it as is (anything else cancels; nothing has been changed yet): " A; [[ "$A" == KEEP ]] || die "Cancelled; nothing was changed"
  jw approved "apply-$STAMP-lcack" lifecycle-approval "$LC_OLDVER" "$LC_OLDVER" "$LC_FPRINT"; ok "Approval recorded (fingerprint $LC_FPRINT)"
elif [[ "$NEED_ACK" == 1 ]]; then todo "WOULD ask your approval (type KEEP) to keep the existing old-version rule(s) unchanged"; fi
ok "No conflict. Scope: $PREFIX/ in the bucket, the Preview role, the existing table (TTL stays off; lifecycle never written)."

say "A-2 Bucket protections (add protection only; no object touched)"
P_WANT='{"BlockPublicAcls":true,"IgnorePublicAcls":true,"BlockPublicPolicy":true,"RestrictPublicBuckets":true}'
has "$P_NOW" "$P_WANT" && ok "Public-access block: all 4 on" || mutate pab "Turn on all 4 public-access block settings" "$P_NOW" "$P_WANT" -- s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration "$P_WANT"
O_WANT='{"Rules":[{"ObjectOwnership":"BucketOwnerEnforced"}]}'
has "$O_NOW" "$O_WANT" && ok "ACLs disabled (BucketOwnerEnforced)" || mutate ownership "Disable ACLs (BucketOwnerEnforced)" "$O_NOW" "$O_WANT" -- s3api put-bucket-ownership-controls --bucket "$BUCKET" --ownership-controls "$O_WANT"
E_WANT='{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
[[ "$ENC_ALG" == AES256 ]] && ok "Default encryption SSE-S3: kept" || mutate encryption "Turn on default encryption (SSE-S3)" "$E_NOW" "$E_WANT" -- s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'
[[ "$(jq -r .Status <<<"$V_NOW")" == Enabled ]] && ok "Versioning on" || mutate versioning "Turn on versioning (keeps every version; nothing is ever expired by Gate A)" "$V_NOW" '{"Status":"Enabled"}' -- s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled

say "A-2 Preview folder $PREFIX/: browser uploads (CORS) and scan-tag protections (bucket policy)"
ok "Lifecycle configuration: not written by Gate A (existing rules kept exactly as they are)"
C_NEW=$(jq -c --argjson o "$OUR_CORS" '. as $d | {CORSRules: ($d.CORSRules + [$o[] | select(. as $x | ($d.CORSRules|index([$x]))|not)])}' <<<"$C_NOW")
[[ "$(canon "$C_NEW")" == "$(canon "$C_NOW")" ]] && ok "CORS rule in place" || \
  mutate cors "CORS: uploads (PUT) from this project's Preview addresses only. Keeps $(jq '.CORSRules|length' <<<"$C_NOW") existing rule(s)" \
    "$C_NOW" "$C_NEW" -- s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "$C_NEW"
POL_NEW=$(jq -c --argjson o "$OUR_STMTS" '. as $d | .Statement = ($d.Statement + [$o[] | select(. as $x | ($d.Statement|index([$x]))|not)])' <<<"$POL_NOW")
[[ "$(canon "$POL_NEW")" == "$(canon "$POL_NOW")" ]] && ok "Bucket policy statements in place" || \
  mutate policy "Bucket policy for $PREFIX/: TLS only; download only when GuardDuty marked clean; only GuardDuty may set or remove the scan tag (also on upload, copy and multipart). Keeps $(jq '.Statement|length' <<<"$POL_NOW") existing statement(s)" \
    "$POL_NOW" "$POL_NEW" -- s3api put-bucket-policy --bucket "$BUCKET" --policy "$POL_NEW"

say "A-3 Existing table: work-list index only (TTL deferred; no record read or changed)"
if [[ "$GSI_NOW" != "[]" ]]; then ok "Index gsi1 exists with the expected schema"
else
  mutate gsi1 "Create index gsi1 (gsi1pk HASH / gsi1sk RANGE, on-demand): work lists for email retry and scan results" null '{"IndexName":"gsi1"}' -- \
    dynamodb update-table --table-name "$TABLE" --attribute-definitions AttributeName=gsi1pk,AttributeType=S AttributeName=gsi1sk,AttributeType=S \
    --global-secondary-index-updates '[{"Create":{"IndexName":"gsi1","KeySchema":[{"AttributeName":"gsi1pk","KeyType":"HASH"},{"AttributeName":"gsi1sk","KeyType":"RANGE"}],"Projection":{"ProjectionType":"ALL"}}}]'
  if [[ "$MODE" == apply ]]; then
    S=""; for i in $(seq 1 60); do S=$(jq -r '.IndexStatus // empty' <<<"$(cur gsi1)"); [[ "$S" == ACTIVE ]] && break; sleep 10; done
    [[ "$S" == ACTIVE ]] && ok "gsi1 ACTIVE" || warn "gsi1 still $S; verify re-checks it"
  fi
fi
echo "  TTL stays OFF in Gate A. It removes only unsent drafts and daily counters, and is enabled later only after"
echo "  the submitted-enquiry protection has been proven on Preview data."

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
  [[ "$(canon "$(cur stack)")" == "$(canon "$STK")" ]] || die "Stack $STACK changed after this run read it. Nothing was deployed. Run plan again."
  SID="apply-$STAMP-stack"; jw intent "$SID" stack "$STK" '{"StackStatus":"CREATE_COMPLETE"}'
  todo "Create/update stack (2-5 minutes)"
  if ! aws cloudformation deploy --stack-name "$STACK" --template-file "$TEMPLATE" --capabilities CAPABILITY_NAMED_IAM \
       --no-fail-on-empty-changeset --parameter-overrides "${PARAMS[@]}" --tags "${TAGS[@]}" 2>"$ERRF"; then
    NOWS=$(cur stack); jw failed "$SID" stack "$STK" "$NOWS" "$(jq -r '.StackId // empty' <<<"$NOWS")"
    rd 'ValidationError~does not exist' cloudformation describe-stack-events --stack-name "$STACK" | jq -r '.StackEvents[]? | select(.ResourceStatus|test("FAILED")) | "    \(.LogicalResourceId): \(.ResourceStatusReason)"' | head -6
    die "Stack failed and AWS rolled it back. It is NOT deleted automatically. $(head -c 300 "$ERRF")"
  fi
  NOWS=$(cur stack); jw done "$SID" stack "$STK" '{"StackStatus":"CREATE_COMPLETE"}'
  [[ "$(jq -r .StackStatus <<<"$NOWS")" =~ ^(CREATE|UPDATE)_COMPLETE$ ]] || die "Stack is $(jq -r .StackStatus <<<"$NOWS")"
  if [[ -z "$STACK_STATUS" ]]; then jw confirmed "$SID" stack "$STK" "$NOWS" "$(jq -r .StackId <<<"$NOWS")"; else jw confirmed "$SID" stack-update "$STK" "$NOWS" "$(jq -r .StackId <<<"$NOWS")"; jw confirmed "$SID-c" stack "$STK" "$NOWS" "$(IDENT stack)"; fi
  ok "Stack $(jq -r .StackStatus <<<"$NOWS") (StackId recorded)"
  NOTIF_AFTER=$(cur notification)
  [[ "$(canon "$NOTIF_AFTER")" != "$(canon "$NOTIF_NOW")" ]] && { jw confirmed "apply-$STAMP-notif" notification "$NOTIF_NOW" "$NOTIF_AFTER"; ok "Event notification set by the malware plan recorded"; }
else todo "WOULD: create/update stack with: ${PARAMS[*]}"; fi

say "A-6 Audit trail (management events only; first copy free) and Access Analyzer (free)"
if [[ "$(jq -r --arg t "$TRAIL" '[.trailList[] | select(.IsMultiRegionTrail and .Name != $t)] | length' <<<"$TRAILS")" != 0 ]]; then
  ok "A multi-region trail already exists: reused (a second copy would be billed)"
else
  if [[ "$(cur logbucket)" != null ]]; then
    CONFIRMED logbucket || die "Bucket $LOGBUCKET exists but was not created by this script"
    ok "Log bucket exists (created by this script)"
  else
    mutate logbucket "Create private log bucket $LOGBUCKET" null '{"exists":true}' -- s3api create-bucket --bucket "$LOGBUCKET" --create-bucket-configuration LocationConstraint="$REGION"
  fi
  LPAB='{"BlockPublicAcls":true,"IgnorePublicAcls":true,"BlockPublicPolicy":true,"RestrictPublicBuckets":true}'
  has "$(cur logbucket-pab)" "$LPAB" && ok "Log bucket: public access blocked" || mutate logbucket-pab "Log bucket: block public access" "$(cur logbucket-pab)" "$LPAB" -- s3api put-public-access-block --bucket "$LOGBUCKET" --public-access-block-configuration "$LPAB"
  LLC='{"Rules":[{"ID":"ricarti-logs-365-days","Status":"Enabled","Filter":{"Prefix":""},"Expiration":{"Days":365},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]}'
  has "$(cur logbucket-lifecycle)" "$LLC" && ok "Log bucket: 365-day retention" || mutate logbucket-lifecycle "Log bucket: keep audit logs 365 days (this bucket holds only logs)" "$(cur logbucket-lifecycle)" "$LLC" -- s3api put-bucket-lifecycle-configuration --bucket "$LOGBUCKET" --lifecycle-configuration "$LLC"
  TRAIL_ARN="arn:aws:cloudtrail:${REGION}:${ACCOUNT}:trail/${TRAIL}"
  LOGPOL=$(jq -nc --arg b "$LOGBUCKET" --arg a "$ACCOUNT" --arg t "$TRAIL_ARN" '{Version:"2012-10-17",Statement:[
    {Sid:"CloudTrailAclCheck",Effect:"Allow",Principal:{Service:"cloudtrail.amazonaws.com"},Action:"s3:GetBucketAcl",Resource:"arn:aws:s3:::\($b)",Condition:{StringEquals:{"aws:SourceArn":$t}}},
    {Sid:"CloudTrailWrite",Effect:"Allow",Principal:{Service:"cloudtrail.amazonaws.com"},Action:"s3:PutObject",Resource:"arn:aws:s3:::\($b)/AWSLogs/\($a)/*",Condition:{StringEquals:{"aws:SourceArn":$t,"s3:x-amz-acl":"bucket-owner-full-control"}}},
    {Sid:"DenyInsecureTransport",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:["arn:aws:s3:::\($b)","arn:aws:s3:::\($b)/*"],Condition:{Bool:{"aws:SecureTransport":"false"}}}]}')
  has "$(cur logbucket-policy)" "$LOGPOL" && ok "Log bucket policy in place" || mutate logbucket-policy "Log bucket policy: only this trail may write; TLS only" "$(cur logbucket-policy)" "$LOGPOL" -- s3api put-bucket-policy --bucket "$LOGBUCKET" --policy "$LOGPOL"
  [[ "$(cur trail)" != null ]] && ok "Trail $TRAIL exists" || mutate trail "Create multi-region trail $TRAIL (management events, log-file validation)" null '{"IsMultiRegionTrail":true}' -- \
    cloudtrail create-trail --name "$TRAIL" --s3-bucket-name "$LOGBUCKET" --is-multi-region-trail --include-global-service-events --enable-log-file-validation \
    --tags-list Key=Company,Value=RicartiDrywall Key=Project,Value=DigitalTransformation
  has "$(cur trail-logging)" '{"IsLogging":true}' && ok "Trail logging" || mutate trail-logging "Start logging" '{"IsLogging":false}' '{"IsLogging":true}' -- cloudtrail start-logging --name "$TRAIL"
fi
[[ "$(jq -r '[.analyzers[] | select(.status=="ACTIVE")] | length' <<<"$ANALYZERS")" != 0 ]] && ok "Access Analyzer exists" || \
  mutate analyzer "Create IAM Access Analyzer (external access, free)" null '{"status":"ACTIVE"}' -- accessanalyzer create-analyzer --analyzer-name "$ANALYZER" --type ACCOUNT --tags Company=RicartiDrywall,Project=DigitalTransformation

say "A-7 Vercel values — Preview, branch preview/task-010-storage-uploads only (production gets none)"
ROLE_OUT=""; if [[ "$(cur stack)" != null ]]; then ROLE_OUT=$(stack_out UploadsRoleArn); fi
cat <<EOF
    RD_UPLOADS_ENABLED = true
    RD_S3_BUCKET       = $BUCKET
    RD_S3_PREFIX       = $PREFIX
    RD_DDB_TABLE       = $TABLE
    RD_DDB_KEY         = enquiryId
    RD_AWS_REGION      = $REGION
    AWS_ROLE_ARN       = ${ROLE_OUT:-$UPLOAD_ROLE_ARN}
  App secrets: bash ricarti-gate-a.sh secrets   (created once, never printed)
EOF
say "Estimated monthly cost (USD, before 13% HST; 1 USD = 1.44 CAD)"
cat <<'EOF'
  Preview (testing only): under USD 0.50 / CAD 0.72. Production later (Gate B): about USD 1-12 / CAD 1.44-17.28.
  Budget alerts at USD 5, 10, 20 actual and 20 forecast are WARNINGS, not limits.
  Emergency stop: RD_UPLOADS_ENABLED=false in Vercel (Preview), then redeploy.
EOF
if [[ "$MODE" == plan ]]; then say "PLAN finished — nothing was changed."
else say "APPLY finished. Next: bash ricarti-gate-a.sh verify   then   bash ricarti-gate-a.sh scan-test"; fi
