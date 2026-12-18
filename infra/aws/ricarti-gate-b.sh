#!/usr/bin/env bash
# =====================================================================================================
#  RICARTI DRYWALL — GATE B v1: production for website document uploads (Task 010)
#  AWS CloudShell, Canada (Central) ca-central-1, signed in with AdministratorAccess. Requires Gate A (verified).
#
#    bash ricarti-gate-b.sh plan          read-only: safety checks + what WOULD change (default)
#    bash ricarti-gate-b.sh apply         makes the Gate B changes; asks you to type APPLY (and KEEP for the lifecycle rule)
#    bash ricarti-gate-b.sh verify        read-only checks of Preview AND production, incl. IAM simulation; exit 1 on any failure
#    bash ricarti-gate-b.sh scan-test     ACTIVE test of pending/ with 2 synthetic files; always cleaned up
#    bash ricarti-gate-b.sh secrets       creates the 2 PRODUCTION app secrets once in a private file (never printed)
#    bash ricarti-gate-b.sh files-report  read-only: enquiry folders per environment, sizes, status; flags abandoned uploads
#    bash ricarti-gate-b.sh purge <preview|pending> RD-YYMMDD-XXXXX
#                                         deletes ONE enquiry's files (all versions) and its records, after typed confirmation
#    bash ricarti-gate-b.sh rollback      reverses only confirmed Gate B changes, after identity and drift checks
#
#  What Gate B changes (nothing else):
#    1. Bucket policy: 4 protections for pending/ (TLS only, download only when scanned clean, only GuardDuty tags it)
#    2. CORS: uploads (PUT) from https://ricartidrywall.ca and https://www.ricartidrywall.ca
#    3. Preview stack update: the SAME GuardDuty plan also scans pending/ (in place, no interruption to preview/ scanning)
#    4. New stack ricarti-website-uploads-production: production upload role + table ricarti-enquiries (table is retained
#       if the stack is ever deleted, and has deletion protection)
#  Same safety model as Gate A v3.4: one run at a time, write-ahead journal, drift check before every write, fail closed,
#  lifecycle never written, nothing pre-existing deleted, AWS-normalized exact comparisons.
#  Once Gate B is applied, do NOT run the Gate A script's apply or rollback again: Gate A manages the old template and
#  its rollback would remove the scanning that production now relies on. Gate A verify stays usable read-only.
# =====================================================================================================
set -Eeuo pipefail
shopt -s inherit_errexit
MODE="${1:-plan}"
export AWS_DEFAULT_REGION=ca-central-1 AWS_REGION=ca-central-1 AWS_PAGER=""
REGION=ca-central-1
ACCOUNT=137806983223
BUCKET=ricarti-private-documents-137806983223-ca-central-1-an
PREFIX=pending
PV_PREFIX=preview
TABLE=ricarti-enquiries
PV_TABLE=ricarti-enquiries-preview
STACK=ricarti-website-uploads-production
PV_STACK=ricarti-website-uploads-preview
BUDGET=ricarti-aws-monthly
TEAM=ricarti
PROJECT=ricarti-drywall-website
OIDC_HOST="oidc.vercel.com/${TEAM}"
OIDC_ARN="arn:aws:iam::${ACCOUNT}:oidc-provider/${OIDC_HOST}"
EXPECT_AUD="https://vercel.com/${TEAM}"
SUB_PROD="owner:${TEAM}:project:${PROJECT}:environment:production"
SUB_PREV="owner:${TEAM}:project:${PROJECT}:environment:preview"
UPLOAD_ROLE=ricarti-website-uploads-production
PV_ROLE=ricarti-website-uploads-preview
SCAN_ROLE=ricarti-guardduty-s3-malware-scan
UPLOAD_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/${UPLOAD_ROLE}"
PV_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/${PV_ROLE}"
SCAN_ROLE_ARN="arn:aws:iam::${ACCOUNT}:role/${SCAN_ROLE}"
SCAN_TAG=GuardDutyMalwareScanStatus
TAGS=(Company=RicartiDrywall Project=DigitalTransformation Environment=Production)
GATE_A_JOURNAL="$HOME/ricarti-gate-a/journal.jsonl"
WORK="$HOME/ricarti-gate-b"; JOURNAL="$WORK/journal.jsonl"; STAMP="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$WORK"; chmod 700 "$WORK"
ERRF="$(mktemp)"
CLEANUP=()
exec 8>&1
on_exit() { local c; for c in "${CLEANUP[@]}"; do eval "$c" >&8 2>&8 || printf 'CLEANUP INCOMPLETE: send this output to Claude\n' >&8; done; rm -f "$ERRF"; }
trap on_exit EXIT

B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
say()  { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s[ok]%s %s\n' "$G" "$N" "$*"; }
todo() { printf '  %s[change]%s %s\n' "$Y" "$N" "$*"; }
warn() { printf '  %s[review]%s %s\n' "$Y" "$N" "$*"; }
die()  { printf '\n%s[STOPPED]%s %s\nNothing further was changed. Send this output to Claude.\n' "$R" "$N" "$*" >&2; exit 1; }
trap 'printf "\n%s[STOPPED]%s line %s: %s\nNothing after this step ran. Send this output to Claude.\n" "$R" "$N" "$LINENO" "$BASH_COMMAND" >&2' ERR

case "$MODE" in plan|apply|verify|scan-test|secrets|files-report|purge|rollback) ;; *) die "Use: plan | apply | verify | scan-test | secrets | files-report | purge <preview|pending> RD-... | rollback";; esac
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

# cur TARGET  -> current value of a managed setting (null when absent)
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
    stack)      d=$(rd 'ValidationError~does not exist' cloudformation describe-stacks --stack-name "$STACK"); if [[ -n "$d" ]]; then jq -c '.Stacks[0] | {StackId, StackStatus}' <<<"$d"; else echo null; fi;;
    pstack)     d=$(rd 'ValidationError~does not exist' cloudformation describe-stacks --stack-name "$PV_STACK")
                if [[ -n "$d" ]]; then jq -c '.Stacks[0] | {StackId, StackStatus, ScanPending: ([.Parameters[]? | select(.ParameterKey=="ScanPending") | .ParameterValue][0] // "false")}' <<<"$d"; else echo null; fi;;
    *) die "internal: unknown target $1";;
  esac
}
identity_of() { case "$1" in stack|pstack) jq -r '.StackId // empty' <<<"$2";; *) echo "";; esac; }

# ================================================================================================ SECRETS
if [[ "$MODE" == secrets ]]; then
  SDIR="$WORK/secrets"; SFILE="$SDIR/vercel-production.env"
  if [[ -f "$SFILE" ]]; then ok "Production secrets already exist (created $(date -r "$SFILE" '+%F %T')). NOT regenerated."
  else
    mkdir -p "$SDIR"; chmod 700 "$SDIR"; umask 077
    { echo "# Vercel > ricarti-drywall-website > Settings > Environment Variables > PRODUCTION only, Sensitive. New values, not the Preview ones."
      echo "# Never send these values to anyone, including Claude."
      echo "RD_UPLOAD_SESSION_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"
      echo "CRON_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=' | cut -c1-48)"; } >"$SFILE"
    chmod 600 "$SFILE"; ok "Created once: $SFILE (readable only by you)"
  fi
  echo "  Copy one value at a time:  sed -n 's/^RD_UPLOAD_SESSION_SECRET=//p' $SFILE ; read -p 'Copied? Enter to clear' ; clear"
  echo "                             sed -n 's/^CRON_SECRET=//p' $SFILE ; read -p 'Copied? Enter to clear' ; clear"
  echo "  After the production smoke test:  shred -u $SFILE"
  exit 0
fi

# ============================================================================================== PREFLIGHT
say "Preflight (read-only)"
ID=$(rd '' sts get-caller-identity)
[[ "$(jq -r .Account <<<"$ID")" == "$ACCOUNT" ]] || die "Wrong account: $(jq -r .Account <<<"$ID")"
ARN=$(jq -r .Arn <<<"$ID"); ok "Account $ACCOUNT, signed in as ${ARN##*/AWSReservedSSO_}"
[[ "$ARN" == *AWSReservedSSO_AdministratorAccess* ]] || die "Run this as AdministratorAccess (now: $ARN)."
LOC=$(rd 'NoSuchBucket' s3api get-bucket-location --bucket "$BUCKET"); [[ -n "$LOC" ]] || die "Bucket $BUCKET not found"
[[ "$(jq -r '.LocationConstraint // empty' <<<"$LOC")" == "$REGION" ]] || die "Bucket is not in $REGION"

valid_ref() { [[ "$1" =~ ^RD-[0-9]{6}-[A-Z2-9]{5}$ ]]; }
table_for() { [[ "$1" == pending ]] && echo "$TABLE" || echo "$PV_TABLE"; }
meta_status() {  # meta_status TABLE REF -> status of the enquiry record (no other field is read)
  local d; d=$(rd 'ResourceNotFoundException' dynamodb get-item --table-name "$1" --key "{\"enquiryId\":{\"S\":\"ENQ#$2|META\"}}" \
    --projection-expression '#s' --expression-attribute-names '{"#s":"status"}')
  jq -r '.Item.status.S // "none"' <<<"${d:-null}"
}

# ========================================================================================= FILES-REPORT
if [[ "$MODE" == files-report ]]; then
  say "Enquiry folders (counts and sizes only; no file names or contents are shown)"
  NOWS=$(date +%s)
  for env in "$PV_PREFIX" "$PREFIX"; do
    T=$(table_for "$env")
    echo; echo "  $env/  (records in $T)"
    printf '    %-18s %5s %9s  %-10s  %-13s  %s\n' REFERENCE FILES MB 'LAST FILE' STATUS CLASS
    FOLDERS=$(rd '' s3api list-objects-v2 --bucket "$BUCKET" --prefix "$env/" --delimiter / | jq -r '.CommonPrefixes[]?.Prefix')
    [[ -z "$FOLDERS" ]] && { echo "    (none)"; continue; }
    while IFS= read -r f; do
      ref=${f#"$env/"}; ref=${ref%/}
      V=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$f")
      n=$(jq '[.Versions[]? | select(.IsLatest)] | length' <<<"$V"); mb=$(jq '[.Versions[]? | select(.IsLatest) | .Size] | add // 0 | . / 1048576 * 10 | floor / 10' <<<"$V")
      last=$(jq -r '[.Versions[]?.LastModified] | max // ""' <<<"$V")
      st=none; valid_ref "$ref" && [[ -n "$(rd 'ResourceNotFoundException' dynamodb describe-table --table-name "$T")" ]] && st=$(meta_status "$T" "$ref")
      age=$(( (NOWS - $(date -d "${last:-@0}" +%s 2>/dev/null || echo 0)) / 86400 ))
      case "$st" in received|notified|notify_pending) cls=submitted;; *) if (( age >= 2 )); then cls='ABANDONED (not submitted, 2+ days)'; else cls='in progress'; fi;; esac
      [[ "$ref" == RD-000000-T* ]] && cls='synthetic scan-test (should be gone)'
      printf '    %-18s %5s %9s  %-10s  %-13s  %s\n' "$ref" "$n" "$mb" "${last:0:10}" "$st" "$cls"
    done <<<"$FOLDERS"
  done
  echo; echo "  Remove one enquiry: bash $(basename "$0") purge <preview|pending> RD-YYMMDD-XXXXX   (asks you to confirm)"
  exit 0
fi

# ================================================================================================ PURGE
if [[ "$MODE" == purge ]]; then
  ENV="${2:-}"; REF="${3:-}"
  [[ "$ENV" == preview || "$ENV" == pending ]] || die "Use: purge <preview|pending> RD-YYMMDD-XXXXX"
  valid_ref "$REF" || die "Not a valid reference: $REF"
  T=$(table_for "$ENV"); P="$ENV/$REF/"
  V=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$P" | jq -c '[(.Versions // [])[], (.DeleteMarkers // [])[] | {Key, VersionId}]')
  ST=$(meta_status "$T" "$REF")
  say "Purge $REF in $ENV/: $(jq length <<<"$V") file version(s)/marker(s); enquiry record status: $ST"
  echo "  This permanently deletes every version of this enquiry's files and its records in $T."
  echo "  The table's point-in-time backups keep deleted records for up to 35 days; S3 keeps nothing."
  if [[ "$ST" == received || "$ST" == notified || "$ST" == notify_pending ]]; then
    read -r -p "This enquiry was SUBMITTED. Type DELETE SUBMITTED $REF to continue: " A; [[ "$A" == "DELETE SUBMITTED $REF" ]] || die "Cancelled; nothing was deleted"
  else
    read -r -p "Type $REF to continue: " A; [[ "$A" == "$REF" ]] || die "Cancelled; nothing was deleted"
  fi
  jw purge-intent "purge-$STAMP" "purge:$ENV/$REF" "$(jq -nc --argjson v "$(jq length <<<"$V")" --arg s "$ST" '{versions:$v,status:$s}')" null
  if [[ "$V" != "[]" ]]; then
    for ((o=0; o<$(jq length <<<"$V"); o+=1000)); do
      CH=$(jq -c ".[$o:$((o+1000))]" <<<"$V")
      RESP=$(wr s3api delete-objects --bucket "$BUCKET" --delete "{\"Objects\":$CH,\"Quiet\":false}")
      ERRS=$(jq -c '[.Errors[]? | {Key, VersionId, Code}]' <<<"$RESP"); [[ "$ERRS" == "[]" ]] || die "S3 refused some deletions: $ERRS"
    done
  fi
  LEFT=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$P" | jq '[(.Versions // [])[], (.DeleteMarkers // [])[]] | length')
  [[ "$LEFT" == 0 ]] || die "$LEFT item(s) remain under $P"
  ok "Files: $(jq length <<<"$V") version(s)/marker(s) deleted, folder confirmed empty"
  NREC=0
  for k in "ENQ#$REF|META" $(for i in $(seq -w 1 25); do echo "ENQ#$REF|FILE#$i"; done) "LIST#$REF|ENQ"; do
    D=$(rd 'ResourceNotFoundException' dynamodb delete-item --table-name "$T" --key "{\"enquiryId\":{\"S\":\"$k\"}}" --return-values ALL_OLD)
    [[ -n "$D" && "$(jq -r '.Attributes // empty | length' <<<"$D")" != "" ]] && NREC=$((NREC+1))
  done
  ok "Records: $NREC deleted from $T"
  jw purge-done "purge-$STAMP" "purge:$ENV/$REF" null "$(jq -nc --argjson r "$NREC" '{records:$r}')"
  say "Purge of $REF finished"
  exit 0
fi

# =================================================================================== STATE + RECONCILIATION
if [[ -s "$JOURNAL" ]]; then
  OPEN=$(jq -sc '[.[] | select(.phase|test("^purge")|not)] | group_by(.id) | map(select((map(.phase) | (index("intent") != null) and (index("confirmed") == null) and (index("recovered") == null) and (index("aborted") == null) and (index("failed") == null)))) | map(.[0])' "$JOURNAL")
  if [[ "$OPEN" != "[]" ]]; then
    say "Reconciling an interrupted run"
    while IFS= read -r e; do
      t=$(jq -r .target <<<"$e"); i=$(jq -r .id <<<"$e"); b=$(jq -c .before <<<"$e"); a=$(jq -c .after <<<"$e"); m=$(jq -r .mode <<<"$e"); now=$(cur "$t")
      if [[ "$t" == stack || "$t" == pstack ]]; then
        st=$(jq -r '.StackStatus // "ABSENT"' <<<"$now")
        case "$st" in
          *_IN_PROGRESS) die "Stack ($t) is $st (still being processed by AWS). Wait a few minutes and run again.";;
          ABSENT) [[ "$a" == null ]] && { jw recovered "$i" "$t" "$b" null "" "$m"; ok "$t: deletion had completed; recorded"; } || { jw aborted "$i" "$t" "$b" "$a" "" "$m"; ok "$t: never created; recorded"; };;
          CREATE_COMPLETE|UPDATE_COMPLETE|UPDATE_ROLLBACK_COMPLETE)
            if [[ "$a" != null ]] && has "$now" "$a"; then jw recovered "$i" "$t" "$b" "$now" "$(identity_of "$t" "$now")" "$m"; ok "$t: change had completed; recorded"
            elif [[ "$b" != null ]] && has "$now" "$(jq -c '{ScanPending}' <<<"$b" 2>/dev/null || echo null)" && [[ "$t" == pstack ]]; then jw aborted "$i" "$t" "$b" "$a" "" "$m"; ok "$t: change never took effect; recorded"
            else jw failed "$i" "$t" "$b" "$now" "$(identity_of "$t" "$now")" "$m"; die "$t is $st but not in the intended state. Send this output to Claude."; fi;;
          *) jw failed "$i" "$t" "$b" "$now" "$(identity_of "$t" "$now")" "$m"; die "Stack ($t) is $st. It is never deleted automatically; send this output to Claude.";;
        esac; continue
      fi
      if { [[ "$a" == null && "$now" == null ]] || { [[ "$a" != null ]] && has "$now" "$a"; }; }; then
        jw recovered "$i" "$t" "$b" "$a" "$(identity_of "$t" "$now")" "$m"; ok "$t: change had completed; recorded as done"
      elif [[ "$(canon "$now")" == "$(canon "$b")" ]]; then
        jw aborted "$i" "$t" "$b" "$a" "" "$m"; ok "$t: change never happened; recorded as not done"
      else die "$t is neither its previous nor its intended value. Manual review needed before anything else."; fi
    done < <(jq -c '.[]' <<<"$OPEN")
  fi
fi
CONFIRMED() { [[ -f "$JOURNAL" ]] && jq -se --arg t "$1" '[.[] | select(.target==$t and (.phase=="confirmed" or .phase=="recovered") and .mode=="apply")] | length > 0' "$JOURNAL" >/dev/null 2>&1; }
IDENT() { jq -sr --arg t "$1" '[.[] | select(.target==$t and (.phase=="confirmed" or .phase=="recovered") and .mode=="apply")] | last | .ident // ""' "$JOURNAL" 2>/dev/null; }
GATE_A_STACK_ID=$(jq -sr '[.[] | select(.target=="stack" and (.phase=="confirmed" or .phase=="recovered") and .mode=="apply")] | last | .ident // ""' "$GATE_A_JOURNAL" 2>/dev/null || true)

# Current state (fail closed)
P_NOW=$(cur pab); O_NOW=$(cur ownership); E_NOW=$(cur encryption); V_NOW=$(cur versioning)
L_NOW=$(cur lifecycle); C_NOW=$(cur cors); POL_NOW=$(cur policy)
ENC_ALG=$(jq -r '.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm // empty' <<<"$E_NOW")
STK=$(cur stack); STACK_STATUS=$(jq -r '.StackStatus // empty' <<<"$STK")
PSTK=$(cur pstack); PSTACK_STATUS=$(jq -r '.StackStatus // empty' <<<"$PSTK")
PV_TDESC=$(rd 'ResourceNotFoundException' dynamodb describe-table --table-name "$PV_TABLE")
TDESC=$(rd 'ResourceNotFoundException' dynamodb describe-table --table-name "$TABLE")
OIDC=$(rd 'NoSuchEntity' iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN")
ROLE_U=$(rd 'NoSuchEntity' iam get-role --role-name "$UPLOAD_ROLE")
ROLE_V=$(rd 'NoSuchEntity' iam get-role --role-name "$PV_ROLE")
ROLE_S=$(rd 'NoSuchEntity' iam get-role --role-name "$SCAN_ROLE")
ANALYZERS=$(rd '' accessanalyzer list-analyzers --type ACCOUNT)
stack_out() { local d; d=$(rd 'ValidationError~does not exist' cloudformation describe-stacks --stack-name "$1"); jq -r --arg k "$2" '.Stacks[0].Outputs[]? | select(.OutputKey==$k) | .OutputValue' <<<"${d:-null}"; }
stack_res() { local d; d=$(rd 'ValidationError~does not exist' cloudformation describe-stack-resources --stack-name "$1" --logical-resource-id "$2"); jq -r '.StackResources[0].PhysicalResourceId // empty' <<<"${d:-null}"; }

# Protections for a folder (identical in form to Gate A's, with Gate B names for pending/)
stmts() {  # stmts PREFIX SIDBASE
  jq -nc --arg b "$BUCKET" --arg p "$1" --arg n "$2" --arg s "$SCAN_ROLE_ARN" --arg k "$SCAN_TAG" '[
 {Sid:"\($n)TlsOnly",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{Bool:{"aws:SecureTransport":"false"}}},
 {Sid:"\($n)DownloadOnlyWhenClean",Effect:"Deny",Principal:"*",Action:["s3:GetObject","s3:GetObjectVersion"],Resource:"arn:aws:s3:::\($b)/\($p)/*",
  Condition:{StringNotEquals:{"s3:ExistingObjectTag/\($k)":"NO_THREATS_FOUND"},ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"\($n)OnlyScannerTags",Effect:"Deny",Principal:"*",
  Action:["s3:PutObjectTagging","s3:PutObjectVersionTagging","s3:DeleteObjectTagging","s3:DeleteObjectVersionTagging"],
  Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"\($n)NoScanTagOnWrite",Effect:"Deny",Principal:"*",Action:"s3:PutObject",Resource:"arn:aws:s3:::\($b)/\($p)/*",
  Condition:{"ForAnyValue:StringEquals":{"s3:RequestObjectTagKeys":[$k]},ArnNotEquals:{"aws:PrincipalArn":$s}}}]' | jq -c "[.[] | $NJ]"
}
OUR_STMTS=$(stmts "$PREFIX" RicartiGateBPending)
GATE_A_STMTS=$(stmts "$PV_PREFIX" RicartiGateAPreview)
OUR_CORS=$(jq -nc '[{ID:"ricarti-production-uploads",AllowedMethods:["PUT"],AllowedHeaders:["content-type"],ExposeHeaders:["ETag"],MaxAgeSeconds:3000,
 AllowedOrigins:["https://ricartidrywall.ca","https://www.ricartidrywall.ca"]}]')
GATE_A_CORS=$(jq -nc '[{ID:"ricarti-preview-uploads",AllowedMethods:["PUT"],AllowedHeaders:["content-type"],ExposeHeaders:["ETag"],MaxAgeSeconds:3000,
 AllowedOrigins:["https://ricarti-drywall-website-*-ricarti.vercel.app"]}]')

# Lifecycle rules reaching pending/ (classified exactly as in Gate A; never written)
LC_SCOPE=$(jq -c --arg p "$PREFIX/" '[.Rules[] | (.Filter.Prefix // .Filter.And.Prefix // .Prefix // "") as $rp
   | select(($p|startswith($rp)) or ($rp|startswith($p)))
   | . + {_scope: (if $rp == "" then "whole bucket" else $rp end),
          _filtered: ([.Filter.Tag, .Filter.And.Tags, .Filter.ObjectSizeGreaterThan, .Filter.And.ObjectSizeGreaterThan, .Filter.ObjectSizeLessThan, .Filter.And.ObjectSizeLessThan] | map(select(. != null)) | length > 0),
          _cls: (if .Status != "Enabled" then "disabled (inactive)"
                 elif ((.Expiration.Days // .Expiration.Date) != null) then "DELETES CURRENT FILES"
                 elif .NoncurrentVersionExpiration != null then "deletes old versions only"
                 else "deletes no file data" end)}]' <<<"$L_NOW")
LC_DESTRUCTIVE=$(jq -c '[.[] | select(._cls=="DELETES CURRENT FILES") | (.ID // "no-id")]' <<<"$LC_SCOPE")
LC_OLDVER=$(jq -c '[.[] | select(._cls=="deletes old versions only") | del(._scope, ._filtered, ._cls)] | sort_by(.ID // "")' <<<"$LC_SCOPE")
LC_FPRINT=$(jq -cS . <<<"$LC_OLDVER" | sha256sum | cut -c1-16)
LC_ABORT=$(jq -c '[.[] | select(.Status=="Enabled" and (._filtered|not) and ((.AbortIncompleteMultipartUpload.DaysAfterInitiation // 999) <= 7)) | (.ID // "no-id")]' <<<"$LC_SCOPE")
NEED_ACK=0
ACKED() { [[ -f "$JOURNAL" ]] && jq -se --arg f "$LC_FPRINT" '[.[] | select(.target=="lifecycle-approval" and .phase=="approved" and .mode=="apply" and .ident==$f)] | length > 0' "$JOURNAL" >/dev/null 2>&1; }

# ============================================================================== BUCKET-WIDE SAFETY CHECKS
bucket_safety() {
  say "Existing bucket-wide settings that could affect production isolation or existing data"
  local bad=0 d
  while IFS= read -r d; do echo "    lifecycle: $d"; done < <(jq -r '.[] | "\(.ID // "no-id") [\(._scope)\(if ._filtered then ", tag/size filter" else "" end)] \(._cls)\(if .AbortIncompleteMultipartUpload then "; aborts unfinished uploads after \(.AbortIncompleteMultipartUpload.DaysAfterInitiation) day(s)" else "" end)\(if .NoncurrentVersionExpiration then "; old versions removed \(.NoncurrentVersionExpiration.NoncurrentDays) days after replacement" else "" end)"' <<<"$LC_SCOPE")
  [[ "$LC_DESTRUCTIVE" == "[]" ]] && ok "No lifecycle rule deletes current files in $PREFIX/" || { warn "Lifecycle rule(s) delete current files in $PREFIX/: $LC_DESTRUCTIVE"; bad=1; }
  [[ "$LC_ABORT" != "[]" ]] && ok "Unfinished uploads in $PREFIX/ cleaned up by existing rule(s) $LC_ABORT (kept as is)" \
    || { warn "No enabled rule aborts unfinished uploads in $PREFIX/ within 7 days (Gate B does not write lifecycle rules)"; bad=1; }
  if [[ "$LC_OLDVER" != "[]" ]]; then
    if ACKED; then ok "Old-version rule(s) $(jq -c '[.[].ID]' <<<"$LC_OLDVER") kept, approved by you for $PREFIX/ (fingerprint $LC_FPRINT, unchanged)"
    elif [[ "$MODE" == verify ]]; then warn "Old-version rule(s) $(jq -c '[.[].ID]' <<<"$LC_OLDVER") not approved for $PREFIX/, or changed since approval"; bad=1
    else NEED_ACK=1; warn "Existing rule(s) $(jq -c '[.[].ID]' <<<"$LC_OLDVER") permanently delete OLD versions in $PREFIX/ (current files never). Kept unchanged; your approval is asked at apply."; fi
  fi
  d=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$PREFIX/" | jq '[(.Versions // [])[], (.DeleteMarkers // [])[]] | length')
  ok "Production folder $PREFIX/ currently holds $d version(s)/delete marker(s) (names not shown)"
  d=$(jq -c --arg a "$ACCOUNT" '[.Statement[] | select((.Sid // "")|test("^RicartiGate[AB]")|not) | select(.Effect=="Allow")
       | select((.Principal=="*") or (.Principal.AWS? // "" | tostring | test($a)|not)) | (.Sid // "no-sid")]' <<<"$POL_NOW")
  [[ "$d" == "[]" ]] && ok "No bucket policy statement grants access outside the account" || { warn "Policy statements grant outside access: $d"; bad=1; }
  d=$(jq -c '[.CORSRules[] | select((.ID // "") as $i | ["ricarti-preview-uploads","ricarti-production-uploads"] | index($i) | not) | select((.AllowedMethods|index("PUT") or index("POST") or index("DELETE")) and (.AllowedOrigins|index("*"))) | (.ID // "no-id")]' <<<"$C_NOW")
  [[ "$d" == "[]" ]] && ok "No other CORS rule allows writes from any website" || { warn "CORS rule(s) allow writes from anywhere: $d"; bad=1; }
  d=$(rd 'ReplicationConfigurationNotFoundError' s3api get-bucket-replication --bucket "$BUCKET")
  [[ -z "$d" ]] && ok "No replication" || { warn "Bucket replication is configured"; bad=1; }
  d=$(rd '' s3control list-access-points --account-id "$ACCOUNT" --bucket "$BUCKET" | jq -c '[.AccessPointList[]?.Name]')
  [[ "$d" == "[]" ]] && ok "No access points on the bucket" || { warn "Access points exist: $d"; bad=1; }
  d=$(rd 'ObjectLockConfigurationNotFoundError' s3api get-object-lock-configuration --bucket "$BUCKET")
  [[ -z "$d" ]] && ok "No Object Lock" || warn "Object Lock is configured: synthetic test files may not be deletable"
  return $bad
}

# =================================================================================== ROLE PERMISSION CHECKS
role_checks() {   # every permission source of all three roles + simulation of the effective result (both folders)
  local FAILS_R=0
  rchk() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS_R=$((FAILS_R+1)); fi; }
  for r in "$UPLOAD_ROLE" "$PV_ROLE" "$SCAN_ROLE"; do
    rchk "$r: no managed policies attached" "$(rd '' iam list-attached-role-policies --role-name "$r" | jq -r '.AttachedPolicies|length==0')"
    rchk "$r: no permissions boundary" "$(rd '' iam get-role --role-name "$r" | jq -r '.Role.PermissionsBoundary == null')"
    rchk "$r: no instance profiles" "$(rd '' iam list-instance-profiles-for-role --role-name "$r" | jq -r '.InstanceProfiles|length==0')"
  done
  for r in "$UPLOAD_ROLE" "$PV_ROLE"; do rchk "$r: exactly one inline policy" "$(rd '' iam list-role-policies --role-name "$r" | jq -r '.PolicyNames==["uploads-least-privilege"]')"; done
  rchk "$SCAN_ROLE: exactly one inline policy" "$(rd '' iam list-role-policies --role-name "$SCAN_ROLE" | jq -r '.PolicyNames==["scan-upload-folder"]')"
  rchk "$SCAN_ROLE: trusted only by GuardDuty malware protection" "$(jq -r '.Role.AssumeRolePolicyDocument.Statement | length==1 and .[0].Principal.Service=="malware-protection-plan.guardduty.amazonaws.com"' <<<"$ROLE_S")"
  trust() { jq -r --arg h "$OIDC_HOST" --arg a "$EXPECT_AUD" --arg s "$2" --arg o "$OIDC_ARN" '
      .Role.AssumeRolePolicyDocument.Statement as $st | ($st|length)==1 and $st[0].Principal.Federated==$o and ($st[0].Condition|keys)==["StringEquals"]
      and $st[0].Condition.StringEquals[$h+":aud"]==$a and $st[0].Condition.StringEquals[$h+":sub"]==$s' <<<"$1"; }
  rchk "$UPLOAD_ROLE: trusted only by this project's PRODUCTION deployments (exact aud + sub)" "$(trust "$ROLE_U" "$SUB_PROD")"
  rchk "$PV_ROLE: trusted only by this project's Preview deployments (exact aud + sub)" "$(trust "$ROLE_V" "$SUB_PREV")"
  local deny; local -a all_u=() all_v=() all_s=()
  docs() { for n in $(rd '' iam list-role-policies --role-name "$1" | jq -r '.PolicyNames[]'); do rd '' iam get-role-policy --role-name "$1" --policy-name "$n" | jq -c .PolicyDocument; done; }
  mapfile -t all_u < <(docs "$UPLOAD_ROLE"); mapfile -t all_v < <(docs "$PV_ROLE"); mapfile -t all_s < <(docs "$SCAN_ROLE")
  deny=$(jq -c --argjson a "$GATE_A_STMTS" '{Version:"2012-10-17", Statement:[(. + $a)[] | del(.Principal)]}' <<<"$OUR_STMTS")
  local PD="arn:aws:s3:::${BUCKET}/${PREFIX}/RD-000000-SIM00/01-x.pdf" PVO="arn:aws:s3:::${BUCKET}/${PV_PREFIX}/RD-000000-SIM00/01-x.pdf"
  local TP="arn:aws:dynamodb:$REGION:$ACCOUNT:table/$TABLE" TV="arn:aws:dynamodb:$REGION:$ACCOUNT:table/$PV_TABLE"
  sim() {  # sim WHO ACTION RESOURCE [EXISTING_TAG] [REQUEST_TAG_KEY]
    local arn ctx; local -a pol
    case "$1" in u) pol=("${all_u[@]}"); arn="$UPLOAD_ROLE_ARN";; v) pol=("${all_v[@]}"); arn="$PV_ROLE_ARN";; *) pol=("${all_s[@]}"); arn="$SCAN_ROLE_ARN";; esac
    ctx=$(jq -nc --arg p "$arn" --arg t "${4:-}" --arg k "${5:-}" '[{ContextKeyName:"aws:PrincipalArn",ContextKeyValues:[$p],ContextKeyType:"string"},
      {ContextKeyName:"aws:SecureTransport",ContextKeyValues:["true"],ContextKeyType:"boolean"}]
      + (if $t=="" then [] else [{ContextKeyName:"s3:ExistingObjectTag/GuardDutyMalwareScanStatus",ContextKeyValues:[$t],ContextKeyType:"string"}] end)
      + (if $k=="" then [] else [{ContextKeyName:"s3:RequestObjectTagKeys",ContextKeyValues:[$k],ContextKeyType:"stringList"}] end)')
    rd '' iam simulate-custom-policy --policy-input-list "${pol[@]}" "$deny" --action-names "$2" --resource-arns "$3" --context-entries "$ctx" \
      | jq -r '.EvaluationResults[0].EvalDecision'
  }
  local got
  while IFS='|' read -r label who action res etag rkey want; do
    res=${res//PD/$PD}; res=${res//PVO/$PVO}; res=${res//TPROD/$TP}; res=${res//TPREV/$TV}
    got=$(sim "$who" "$action" "$res" "$etag" "$rkey"); rchk "$label (got $got)" "$( [[ "$got" == "$want" ]] && echo true || echo false)"
  done <<EOF
Production role can upload to pending/|u|s3:PutObject|PD|||allowed
Production role cannot read an unscanned file|u|s3:GetObject|PD|||explicitDeny
Production role cannot read an infected file|u|s3:GetObject|PD|THREATS_FOUND||explicitDeny
Production role cannot read an infected old version|u|s3:GetObjectVersion|PD|THREATS_FOUND||explicitDeny
Production role can read a file scanned clean|u|s3:GetObject|PD|NO_THREATS_FOUND||allowed
Production role cannot write a scan tag on upload, copy or multipart|u|s3:PutObject|PD||$SCAN_TAG|explicitDeny
Production role cannot set tags|u|s3:PutObjectTagging|PD|||explicitDeny
Production role cannot set version tags|u|s3:PutObjectVersionTagging|PD|||explicitDeny
Production role cannot remove tags|u|s3:DeleteObjectTagging|PD|||explicitDeny
Production role cannot delete old versions|u|s3:DeleteObjectVersion|PD|||implicitDeny
Production role cannot list the bucket|u|s3:ListBucket|arn:aws:s3:::$BUCKET|||implicitDeny
Production role cannot change bucket settings|u|s3:PutBucketPolicy|arn:aws:s3:::$BUCKET|||implicitDeny
ISOLATION: production role cannot write preview/|u|s3:PutObject|PVO|||implicitDeny
ISOLATION: production role cannot read preview/ even when clean|u|s3:GetObject|PVO|NO_THREATS_FOUND||implicitDeny
Production role can write the production table|u|dynamodb:PutItem|TPROD|||allowed
Production role can query the production work-list index|u|dynamodb:Query|TPROD/index/gsi1|||allowed
Production role cannot scan the production table|u|dynamodb:Scan|TPROD|||implicitDeny
Production role cannot delete production records|u|dynamodb:DeleteItem|TPROD|||implicitDeny
ISOLATION: production role cannot read the Preview table|u|dynamodb:GetItem|TPREV|||implicitDeny
Preview role can still upload to preview/|v|s3:PutObject|PVO|||allowed
Preview role can still read clean Preview files|v|s3:GetObject|PVO|NO_THREATS_FOUND||allowed
ISOLATION: Preview role cannot write pending/|v|s3:PutObject|PD|||implicitDeny
ISOLATION: Preview role cannot read pending/ even when clean|v|s3:GetObject|PD|NO_THREATS_FOUND||implicitDeny
ISOLATION: Preview role cannot read the production table|v|dynamodb:GetItem|TPROD|||implicitDeny
Preview role still reads the Preview table|v|dynamodb:GetItem|TPREV|||allowed
Scanner can read an unscanned production upload|s|s3:GetObject|PD|||allowed
Scanner can read an unscanned production version|s|s3:GetObjectVersion|PD|||allowed
Scanner can write the scan tag in pending/|s|s3:PutObjectTagging|PD|||allowed
Scanner still reads unscanned Preview uploads|s|s3:GetObject|PVO|||allowed
Scanner still tags Preview uploads|s|s3:PutObjectTagging|PVO|||allowed
Scanner cannot read outside the two folders|s|s3:GetObject|arn:aws:s3:::$BUCKET/other/x|||implicitDeny
Scanner cannot delete files|s|s3:DeleteObject|PD|||implicitDeny
EOF
  return $FAILS_R
}

plan_view() {  # the bucket's GuardDuty plan, from the Preview stack
  local id; id=$(stack_out "$PV_STACK" MalwareProtectionPlanId); [[ -n "$id" ]] || { echo null; return; }
  rd 'ResourceNotFoundException' guardduty get-malware-protection-plan --malware-protection-plan-id "$id" | jq -c '. // null'
}

# ================================================================================================ VERIFY
if [[ "$MODE" == verify ]]; then
  say "VERIFY Preview and production (read-only; no file or record is touched)"
  FAILS=0; chk() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS=$((FAILS+1)); fi; }
  is() { [[ "$1" == "$2" ]] && echo true || echo false; }
  chk "Public-access block: all 4 on" "$(jq -r '. != null and ([.[]] | all)' <<<"$P_NOW")"
  chk "ACLs disabled (BucketOwnerEnforced)" "$(is "$(jq -r '.Rules[0].ObjectOwnership // empty' <<<"$O_NOW")" BucketOwnerEnforced)"
  chk "Default encryption SSE-S3" "$(is "$ENC_ALG" AES256)"
  chk "Versioning Enabled" "$(is "$(jq -r .Status <<<"$V_NOW")" Enabled)"
  chk "Lifecycle: no rule written by Gate A or B" "$(jq -r '[.Rules[] | select((.ID // "")|test("^ricarti-(preview|production)-"))] | length == 0' <<<"$L_NOW")"
  chk "CORS: Preview rule present exactly (Gate A)" "$(jq -r --argjson o "$GATE_A_CORS" '[.CORSRules[] | select(. == $o[0])] | length == 1' <<<"$C_NOW")"
  chk "CORS: production rule present exactly (Gate B)" "$(jq -r --argjson o "$OUR_CORS" '[.CORSRules[] | select(. == $o[0])] | length == 1' <<<"$C_NOW")"
  chk "Bucket policy: the 4 Gate A statements for preview/ present exactly" "$(jq -r --argjson o "$GATE_A_STMTS" '. as $d | [$o[] | select(. as $x | ($d.Statement|index([$x])))] | length == 4' <<<"$POL_NOW")"
  chk "Bucket policy: the 4 Gate B statements for pending/ present exactly" "$(jq -r --argjson o "$OUR_STMTS" '. as $d | [$o[] | select(. as $x | ($d.Statement|index([$x])))] | length == 4' <<<"$POL_NOW")"
  for T in "$TABLE" "$PV_TABLE"; do
    D=$( [[ "$T" == "$TABLE" ]] && echo "$TDESC" || echo "$PV_TDESC" )
    chk "$T exists, key enquiryId" "$(jq -r '. != null and (.Table.KeySchema|map(.AttributeName+":"+.KeyType)) == ["enquiryId:HASH"]' <<<"${D:-null}")"
    chk "$T: index gsi1 (gsi1pk HASH / gsi1sk RANGE, ALL, ACTIVE)" "$(jq -r '[.Table.GlobalSecondaryIndexes[]? | select(.IndexName=="gsi1") | {k:[.KeySchema[]|.AttributeName+":"+.KeyType], p:.Projection.ProjectionType, s:.IndexStatus}] == [{"k":["gsi1pk:HASH","gsi1sk:RANGE"],"p":"ALL","s":"ACTIVE"}]' <<<"${D:-null}")"
    chk "$T: deletion protection on" "$(jq -r '.Table.DeletionProtectionEnabled == true' <<<"${D:-null}")"
    PITR=$(rd 'ResourceNotFoundException|TableNotFoundException' dynamodb describe-continuous-backups --table-name "$T")
    chk "$T: point-in-time recovery on" "$(jq -r '.ContinuousBackupsDescription.PointInTimeRecoveryDescription.PointInTimeRecoveryStatus == "ENABLED"' <<<"${PITR:-null}")"
    TTL=$(rd 'ResourceNotFoundException' dynamodb describe-time-to-live --table-name "$T")
    chk "$T: TTL NOT enabled" "$(jq -r '(.TimeToLiveDescription.TimeToLiveStatus // "DISABLED") | test("DISABLED")' <<<"${TTL:-null}")"
  done
  chk "Production table billed on demand" "$(jq -r '.Table.BillingModeSummary.BillingMode == "PAY_PER_REQUEST"' <<<"${TDESC:-null}")"
  chk "Production stack complete and created by Gate B" "$( [[ "$STACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ && "$(jq -r .StackId <<<"$STK")" == "$(IDENT stack)" ]] && echo true || echo false)"
  chk "Production table belongs to the production stack (retained if the stack is deleted)" "$(is "$(stack_res "$STACK" EnquiryTable)" "$TABLE")"
  chk "Preview stack complete, the one Gate A created, scanning pending/ too" "$(jq -r --arg id "$GATE_A_STACK_ID" '(.StackStatus|test("^(CREATE|UPDATE)_COMPLETE$")) and .StackId == $id and .ScanPending == "true"' <<<"${PSTK:-null}")"
  MP=$(plan_view)
  chk "Malware plan ACTIVE on exactly preview/ and pending/, tagging on, scanner role" "$(jq -r --arg r "$SCAN_ROLE_ARN" --arg b "$BUCKET" '
      . != null and .Status == "ACTIVE" and .ProtectedResource.S3Bucket.BucketName == $b and (.ProtectedResource.S3Bucket.ObjectPrefixes | sort) == ["pending/","preview/"]
      and .Actions.Tagging.Status == "ENABLED" and .Role == $r' <<<"${MP:-null}")"
  chk "Only one malware plan protects the bucket" "$(rd '' guardduty list-malware-protection-plans | jq -r '.MalwareProtectionPlans|length==1')"
  chk "OIDC provider: issuer $OIDC_HOST, audience $EXPECT_AUD" "$(jq -r --arg u "$OIDC_HOST" --arg a "$EXPECT_AUD" '. != null and .Url == $u and ([.ClientIDList[]] | index($a) != null)' <<<"${OIDC:-null}")"
  BN=$(rd 'NotFoundException' budgets describe-notifications-for-budget --account-id "$ACCOUNT" --budget-name "$BUDGET")
  chk "Budget alerts at 5, 10, 20 actual and 20 forecast" "$(jq -r '. != null and ([.Notifications[] | [.NotificationType, (.Threshold|tonumber), .ComparisonOperator, (.ThresholdType // "PERCENTAGE")]] | sort)
      == [["ACTUAL",5,"GREATER_THAN","ABSOLUTE_VALUE"],["ACTUAL",10,"GREATER_THAN","ABSOLUTE_VALUE"],["ACTUAL",20,"GREATER_THAN","ABSOLUTE_VALUE"],["FORECASTED",20,"GREATER_THAN","ABSOLUTE_VALUE"]]' <<<"${BN:-null}")"
  chk "Audit trail logging" "$(rd 'TrailNotFoundException' cloudtrail get-trail-status --name ricarti-management-trail | jq -r '.IsLogging == true')"
  chk "Access Analyzer active" "$(jq -r '[.analyzers[] | select(.status=="ACTIVE")] | length > 0' <<<"$ANALYZERS")"
  bucket_safety || chk "Existing bucket-wide settings safe for production" false
  say "Role permissions: every source checked; effective result simulated for both folders and both tables"
  if [[ -n "$ROLE_U" && -n "$ROLE_V" && -n "$ROLE_S" ]]; then role_checks || FAILS=$((FAILS+$?)); else chk "All three roles exist" false; fi
  say "Vercel production token claims the production role expects"
  echo "    iss = https://${OIDC_HOST}    aud = ${EXPECT_AUD}    sub = ${SUB_PROD}"
  say "Result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && { echo "Gate B verified."; exit 0; } || exit 1
fi

# ============================================================================================= SCAN-TEST
if [[ "$MODE" == scan-test ]]; then
  say "ACTIVE test of $PREFIX/ with 2 synthetic files (always removed, even if a test fails)"
  [[ "$STACK_STATUS" =~ _COMPLETE$ && "$(jq -r .StackId <<<"$STK")" == "$(IDENT stack)" ]] || die "Run apply and verify first"
  TP="${PREFIX}/RD-000000-T$(date +%s)${RANDOM}/"; FAILS=0
  read -r -p "Type TEST to upload a synthetic clean file and the harmless EICAR test string to ${TP}: " A; [[ "$A" == TEST ]] || die "Cancelled"
  cleanup_test() {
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
  printf 'Ricarti Gate B synthetic clean file\n' >"$WORK/clean.txt"
  printf '%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' >"$WORK/eicar.txt"
  wr s3api put-object --bucket "$BUCKET" --key "${TP}00-clean.txt" --body "$WORK/clean.txt" >/dev/null
  wr s3api put-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" --body "$WORK/eicar.txt" >/dev/null
  tag() { rd '' s3api get-object-tagging --bucket "$BUCKET" --key "$1" | jq -r --arg k "$SCAN_TAG" '.TagSet[]? | select(.Key==$k) | .Value'; }
  C=""; E=""; for i in $(seq 1 30); do C=$(tag "${TP}00-clean.txt"); E=$(tag "${TP}01-eicar.txt"); [[ -n "$C" && -n "$E" ]] && break; sleep 10; done
  t() { if [[ "$2" == true ]]; then ok "PASS  $1"; else printf '  %s[FAIL]%s %s\n' "$R" "$N" "$1"; FAILS=$((FAILS+1)); fi; }
  denied() { aws "$@" >/dev/null 2>"$ERRF" && echo false || { grep -q AccessDenied "$ERRF" && echo true || { echo "unexpected: $(head -c 150 "$ERRF")" >&2; echo false; }; }; }
  t "GuardDuty scans pending/: clean file tagged NO_THREATS_FOUND (got ${C:-none})" "$( [[ "$C" == NO_THREATS_FOUND ]] && echo true || echo false)"
  t "Test virus tagged THREATS_FOUND (got ${E:-none})" "$( [[ "$E" == THREATS_FOUND ]] && echo true || echo false)"
  EV=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "${TP}01-eicar.txt" | jq -r '.Versions[0].VersionId // "null"')
  t "Infected file cannot be downloaded" "$(denied s3api get-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" "$WORK/x")"
  t "Infected file version cannot be downloaded" "$(denied s3api get-object --bucket "$BUCKET" --key "${TP}01-eicar.txt" --version-id "$EV" "$WORK/x")"
  t "Upload with a forged clean tag is refused" "$(denied s3api put-object --bucket "$BUCKET" --key "${TP}02-forged.txt" --body "$WORK/eicar.txt" --tagging "${SCAN_TAG}=NO_THREATS_FOUND")"
  t "Copy with a forged clean tag is refused" "$(denied s3api copy-object --bucket "$BUCKET" --key "${TP}03-copy.txt" --copy-source "${BUCKET}/${TP}00-clean.txt" --tagging-directive REPLACE --tagging "${SCAN_TAG}=NO_THREATS_FOUND")"
  t "Multipart upload with a forged clean tag is refused" "$(denied s3api create-multipart-upload --bucket "$BUCKET" --key "${TP}04-mpu.txt" --tagging "${SCAN_TAG}=NO_THREATS_FOUND")"
  t "Re-tagging the infected file as clean is refused" "$(denied s3api put-object-tagging --bucket "$BUCKET" --key "${TP}01-eicar.txt" --tagging "TagSet=[{Key=${SCAN_TAG},Value=NO_THREATS_FOUND}]")"
  t "Removing the infected tag is refused" "$(denied s3api delete-object-tagging --bucket "$BUCKET" --key "${TP}01-eicar.txt")"
  rm -f "$WORK/eicar.txt" "$WORK/clean.txt" "$WORK/x"
  CLEANUP=(); cleanup_test || FAILS=$((FAILS+1))
  say "Result: $FAILS check(s) failed"; [[ $FAILS == 0 ]] && exit 0 || exit 1
fi

# ====================================================================================== STACK DEPLOYMENT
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
  CreateScanning:
    Type: String
    AllowedValues: ['true', 'false']
    Default: 'true'
    Description: true only in the stack that owns the bucket's GuardDuty plan (AWS allows one plan per bucket)
  ScanPending:
    Type: String
    AllowedValues: ['true', 'false']
    Default: 'false'
    Description: Gate B - the same GuardDuty plan also scans the production folder pending/
  CreateTable:
    Type: String
    AllowedValues: ['true', 'false']
    Default: 'false'
    Description: Gate B - create the production enquiry table (kept if the stack is ever deleted)

Conditions:
  MakeOidc: !Equals [!Ref CreateOidcProvider, 'true']
  MakeBudget: !Equals [!Ref CreateBudget, 'true']
  MakeScan: !Equals [!Ref CreateScanning, 'true']
  AlsoPending: !And [!Condition MakeScan, !Equals [!Ref ScanPending, 'true']]
  MakeTable: !Equals [!Ref CreateTable, 'true']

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
    Condition: MakeScan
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
                Resource:
                  - !Sub arn:aws:s3:::${BucketName}/${KeyPrefix}/*
                  - !If [AlsoPending, !Sub 'arn:aws:s3:::${BucketName}/pending/*', !Ref AWS::NoValue]
              - Effect: Allow
                Action: [s3:PutObject]
                Resource: !Sub arn:aws:s3:::${BucketName}/malware-protection-resource-validation-object

  MalwareProtectionPlan:
    Type: AWS::GuardDuty::MalwareProtectionPlan
    Condition: MakeScan
    Properties:
      Role: !GetAtt MalwareScanRole.Arn
      ProtectedResource:
        S3Bucket:
          BucketName: !Ref BucketName
          ObjectPrefixes:                 # changing this list updates the plan in place (no interruption)
            - !Sub '${KeyPrefix}/'
            - !If [AlsoPending, 'pending/', !Ref AWS::NoValue]
      Actions:
        Tagging: { Status: ENABLED }    # adds GuardDutyMalwareScanStatus to every scanned object

  EnquiryTable:
    Type: AWS::DynamoDB::Table
    Condition: MakeTable
    DeletionPolicy: Retain                # never deleted with the stack: customer enquiries
    UpdateReplacePolicy: Retain
    Properties:
      TableName: !Ref TableName
      BillingMode: PAY_PER_REQUEST
      DeletionProtectionEnabled: true
      PointInTimeRecoverySpecification: { PointInTimeRecoveryEnabled: true }
      AttributeDefinitions:
        - { AttributeName: enquiryId, AttributeType: S }
        - { AttributeName: gsi1pk, AttributeType: S }
        - { AttributeName: gsi1sk, AttributeType: S }
      KeySchema: [{ AttributeName: enquiryId, KeyType: HASH }]     # same key as the validated Preview table
      GlobalSecondaryIndexes:
        - IndexName: gsi1
          KeySchema: [{ AttributeName: gsi1pk, KeyType: HASH }, { AttributeName: gsi1sk, KeyType: RANGE }]
          Projection: { ProjectionType: ALL }
      Tags:
        - { Key: Company, Value: RicartiDrywall }
        - { Key: Project, Value: DigitalTransformation }
        - { Key: Environment, Value: !Ref VercelEnvironment }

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
    Condition: MakeScan
    Description: Role GuardDuty uses to scan uploads (the only principal allowed to tag them or read unscanned files)
    Value: !GetAtt MalwareScanRole.Arn
  MalwareProtectionPlanId:
    Condition: MakeScan
    Value: !Ref MalwareProtectionPlan
  KeyPrefix:
    Value: !Ref KeyPrefix
RICARTI_TEMPLATE
pv_params() {  # Preview stack update: only the 3 new parameters are given; every existing parameter keeps its current value
  printf '%s\n' "ScanPending=$1" CreateScanning=true CreateTable=false     # (aws cloudformation deploy reuses unspecified values)
}
deploy() {  # deploy TARGET STACKNAME TAGS_ENV BEFORE AFTER PARAM...   journaled stack create/update; never deletes on failure
  local t="$1" name="$2" envtag="$3" b="$4" a="$5"; shift 5
  local id="$MODE-$STAMP-$t" now pre
  pre=$(cur "$t"); [[ "$(canon "$pre")" == "$(canon "$b")" ]] || { jw drift "$id" "$t" "$b" "$pre"; die "$t changed after this run read it. Nothing was deployed. Run plan again."; }
  jw intent "$id" "$t" "$b" "$a"
  if ! aws cloudformation deploy --stack-name "$name" --template-file "$TEMPLATE" --capabilities CAPABILITY_NAMED_IAM \
       --no-fail-on-empty-changeset --parameter-overrides "$@" --tags Company=RicartiDrywall Project=DigitalTransformation "Environment=$envtag" 2>"$ERRF"; then
    now=$(cur "$t"); jw failed "$id" "$t" "$b" "$now" "$(identity_of "$t" "$now")"
    rd 'ValidationError~does not exist' cloudformation describe-stack-events --stack-name "$name" | jq -r '.StackEvents[]? | select(.ResourceStatus|test("FAILED")) | "    \(.LogicalResourceId): \(.ResourceStatusReason)"' | head -6
    die "Stack $name failed; AWS rolled it back. It is NOT deleted automatically. $(head -c 300 "$ERRF")"
  fi
  jw done "$id" "$t" "$b" "$a"; now=$(cur "$t")
  has "$now" "$a" || { jw mismatch "$id" "$t" "$b" "$now"; die "$t is not in the expected state after deployment: $now"; }
  jw confirmed "$id" "$t" "$b" "$now" "$(identity_of "$t" "$now")"; ok "Stack $name $(jq -r .StackStatus <<<"$now") (StackId recorded)"
}

# ============================================================================================== ROLLBACK
if [[ "$MODE" == rollback ]]; then
  say "ROLLBACK — reverse only confirmed Gate B changes, after identity and drift checks"
  [[ -s "$JOURNAL" ]] || die "No recorded Gate B changes"
  APPLIED=$(jq -sc '[.[] | select(.mode=="apply" and (.phase=="confirmed" or .phase=="recovered"))] | group_by(.target) | map(last) | sort_by(.seq) | reverse' "$JOURNAL")
  [[ "$APPLIED" != "[]" ]] || die "No confirmed Gate B changes to reverse"
  echo "  First set RD_UPLOADS_ENABLED=false in Vercel (Production) and redeploy, so no upload is in progress."
  read -r -p "Type ROLLBACK to continue: " A; [[ "$A" == ROLLBACK ]] || die "Cancelled"
  PV=$(rd '' s3api list-object-versions --bucket "$BUCKET" --prefix "$PREFIX/" --max-items 1 | jq '[(.Versions // [])[], (.DeleteMarkers // [])[]] | length')
  KEPT=0; keep() { warn "KEPT: $1"; KEPT=$((KEPT+1)); }
  minus_added() {
    local b a; b=$(jq -c "[.[] | $NJ]" <<<"${2:-[]}"); a=$(jq -c "[.[] | $NJ]" <<<"${3:-[]}")
    jq -c --argjson b "$b" --argjson a "$a" "def nj: walk(if type==\"array\" and length==1 and (.[0]|type) != \"object\" then .[0] else . end);
      ([\$a[] | select(. as \$x | (\$b | index([\$x])) | not)]) as \$added | [.[] | select((nj) as \$x | (\$added | index([\$x])) | not)]" <<<"$1"; }
  drift_ok() { local did ds; did=$(wr cloudformation detect-stack-drift --stack-name "$1" | jq -r .StackDriftDetectionId)
    for _ in $(seq 1 30); do ds=$(rd '' cloudformation describe-stack-drift-detection-status --stack-drift-detection-id "$did"); [[ "$(jq -r .DetectionStatus <<<"$ds")" != DETECTION_IN_PROGRESS ]] && break; sleep 5; done
    [[ "$(jq -r .StackDriftStatus <<<"$ds")" == IN_SYNC ]]; }
  while IFS= read -r e; do
    T=$(jq -r .target <<<"$e"); BEF=$(jq -c .before <<<"$e"); AFT=$(jq -c .after <<<"$e"); IDN=$(jq -r .ident <<<"$e")
    case "$T" in
      lifecycle-approval) continue;;
      stack)
        NOW=$(cur stack); [[ "$NOW" == null ]] && { ok "production stack already gone"; continue; }
        [[ "$(jq -r .StackId <<<"$NOW")" == "$IDN" ]] || { keep "production stack is not the one Gate B created; not touched"; continue; }
        drift_ok "$STACK" || { keep "production stack has drifted from its template; review before deleting"; continue; }
        mutate stack "Delete stack $STACK (production upload role). The table $TABLE is RETAINED with its records and deletion protection" "$NOW" null -- cloudformation delete-stack --stack-name "$STACK";;
      pstack)
        NOW=$(cur pstack); [[ "$NOW" == null ]] && { keep "Preview stack not found; nothing to revert"; continue; }
        [[ "$(jq -r .StackId <<<"$NOW")" == "$IDN" ]] || { keep "Preview stack is not the one Gate B updated; not touched"; continue; }
        [[ "$(cur stack)" == null ]] || { keep "scanning of $PREFIX/: the production stack still exists"; continue; }
        [[ "$PV" != 0 ]] && { keep "scanning of $PREFIX/: $PREFIX/ still holds files or versions; scanning stays on"; continue; }
        drift_ok "$PV_STACK" || { keep "Preview stack has drifted; review before changing it"; continue; }
        mapfile -t PP < <(pv_params false)
        deploy pstack "$PV_STACK" Preview "$NOW" '{"StackStatus":"UPDATE_COMPLETE","ScanPending":"false"}' "${PP[@]}";;
      policy)
        [[ "$PV" != 0 ]] && { keep "pending/ protections: $PREFIX/ still holds files or versions; removing them could expose quarantined files"; continue; }
        NOW=$(cur policy); CURL=$(jq -c '.Statement' <<<"$NOW"); NEWL=$(minus_added "$CURL" "$(jq -c '.Statement // []' <<<"$BEF")" "$(jq -c '.Statement // []' <<<"$AFT")")
        [[ "$(canon "$CURL")" == "$(canon "$NEWL")" ]] && { ok "policy: Gate B statements already gone"; continue; }
        NEWDOC=$(jq -c --argjson s "$NEWL" '.Statement=$s' <<<"$NOW")
        mutate policy "Remove only the Gate B policy statements (Gate A and your own statements stay)" "$NOW" "$NEWDOC" -- s3api put-bucket-policy --bucket "$BUCKET" --policy "$NEWDOC";;
      cors)
        NOW=$(cur cors); CURL=$(jq -c '.CORSRules' <<<"$NOW"); NEWL=$(minus_added "$CURL" "$(jq -c '.CORSRules // []' <<<"$BEF")" "$(jq -c '.CORSRules // []' <<<"$AFT")")
        [[ "$(canon "$CURL")" == "$(canon "$NEWL")" ]] && { ok "cors: Gate B rule already gone"; continue; }
        NEWDOC=$(jq -nc --argjson l "$NEWL" '{CORSRules: $l}')
        mutate cors "Remove only the Gate B CORS rule" "$NOW" "$NEWDOC" -- s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "$NEWDOC";;
      *) keep "unrecognised journal target $T";;
    esac
  done < <(jq -c '.[]' <<<"$APPLIED")
  say "Rollback finished. $KEPT item(s) deliberately kept (listed above). Never touched: files, the tables, Gate A, encryption, versioning, lifecycle."
  exit 0
fi

# ============================================================================================ PLAN / APPLY
[[ "$MODE" == apply ]] && { read -r -p "Type APPLY to make the Gate B changes in account $ACCOUNT: " A; [[ "$A" == APPLY ]] || die "Cancelled"; }

say "Safety checks (stop on anything unexpected)"
[[ -n "$GATE_A_STACK_ID" ]] || die "Gate A journal not found at $GATE_A_JOURNAL (or no confirmed Gate A stack). Gate B builds on a verified Gate A."
[[ "$PSTACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ ]] || die "Preview stack $PV_STACK is ${PSTACK_STATUS:-missing}"
[[ "$(jq -r .StackId <<<"$PSTK")" == "$GATE_A_STACK_ID" ]] || die "Preview stack is not the one Gate A created"
ok "Gate A foundation: Preview stack $PSTACK_STATUS, created by Gate A"
[[ -n "$PV_TDESC" ]] || die "Preview table $PV_TABLE not found"
GA=$(jq -r --argjson o "$GATE_A_STMTS" '. as $d | [$o[] | select(. as $x | ($d.Statement|index([$x])))] | length' <<<"$POL_NOW")
[[ "$GA" == 4 ]] || die "Gate A protections for preview/ are not all in place ($GA of 4). Run Gate A verify first."
ok "Gate A protections for preview/ in place (kept unchanged)"
if [[ -n "$STACK_STATUS" ]]; then
  [[ "$STACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ ]] || die "Stack $STACK is $STACK_STATUS. It is never deleted automatically; send this output to Claude."
  [[ "$(jq -r .StackId <<<"$STK")" == "$(IDENT stack)" ]] || die "Stack $STACK ($STACK_STATUS) exists but was not created by this script. It is not touched."
else
  [[ -z "$ROLE_U" ]] || die "Role $UPLOAD_ROLE exists outside Gate B"
  [[ -z "$TDESC" ]] || die "Table $TABLE already exists outside Gate B; it is never adopted or overwritten"
fi
[[ -n "$OIDC" ]] || die "Vercel OIDC provider $OIDC_ARN not found (Gate A creates or reuses it)"
[[ "$(jq -r .Url <<<"$OIDC")" == "$OIDC_HOST" && "$(jq -r --arg a "$EXPECT_AUD" '[.ClientIDList[]]|index($a) != null' <<<"$OIDC")" == true ]] || die "OIDC provider issuer or audience unexpected"
ok "Vercel OIDC provider reused (issuer and audience correct)"
NPLANS=$(rd '' guardduty list-malware-protection-plans | jq '.MalwareProtectionPlans|length')
MP=$(plan_view)
[[ "$NPLANS" == 1 && "$(jq -r '.Status' <<<"$MP")" == ACTIVE ]] || die "Expected exactly one ACTIVE malware plan (the Preview stack's); found $NPLANS"
ok "Existing GuardDuty plan ACTIVE on $(jq -c '.ProtectedResource.S3Bucket.ObjectPrefixes' <<<"$MP"); it is extended, never replaced"
[[ -z "$ENC_ALG" || "$ENC_ALG" == AES256 ]] || die "Bucket uses $ENC_ALG; the scanner has no KMS permission"
for s in $(jq -r '.[].Sid' <<<"$OUR_STMTS"); do
  HAVE=$(jq -c --arg s "$s" '[.Statement[]? | select(.Sid==$s)][0] // empty' <<<"$POL_NOW"); WANT=$(jq -c --arg s "$s" '.[] | select(.Sid==$s)' <<<"$OUR_STMTS")
  [[ -z "$HAVE" || "$(canon "$HAVE")" == "$(canon "$WANT")" ]] || die "Bucket policy statement $s exists with different content"
done
H=$(jq -c '[.CORSRules[] | select(.ID=="ricarti-production-uploads")]' <<<"$C_NOW"); [[ "$H" == "[]" || "$(canon "$H")" == "$(canon "$OUR_CORS")" ]] || die "CORS rule ricarti-production-uploads exists with different content"
bucket_safety || die "An existing bucket-wide setting could affect production isolation or existing data (marked [review] above)"
if [[ "$NEED_ACK" == 1 && "$MODE" == apply ]]; then
  say "Your approval: keep the existing old-version rule(s), which also cover $PREFIX/"
  jq -r '.[] | "    \(.ID): old (replaced or deleted) versions are permanently removed \(.NoncurrentVersionExpiration.NoncurrentDays) days later; current files are never touched"' <<<"$LC_OLDVER"
  read -r -p "Type KEEP to approve keeping it as is (anything else cancels; nothing has been changed yet): " A; [[ "$A" == KEEP ]] || die "Cancelled; nothing was changed"
  jw approved "apply-$STAMP-lcack" lifecycle-approval "$LC_OLDVER" "$LC_OLDVER" "$LC_FPRINT"; ok "Approval recorded (fingerprint $LC_FPRINT)"
elif [[ "$NEED_ACK" == 1 ]]; then todo "WOULD ask your approval (type KEEP) to keep the existing old-version rule(s) unchanged"; fi
ok "No conflict. Lifecycle, encryption, versioning, ownership, public-access block and every Gate A setting stay unchanged."

say "B-1 Protections for $PREFIX/ (before anything can be uploaded there)"
POL_NEW=$(jq -c --argjson o "$OUR_STMTS" '. as $d | .Statement = ($d.Statement + [$o[] | select(. as $x | ($d.Statement|index([$x]))|not)])' <<<"$POL_NOW")
[[ "$(canon "$POL_NEW")" == "$(canon "$POL_NOW")" ]] && ok "Gate B policy statements in place" || \
  mutate policy "Bucket policy for $PREFIX/: TLS only; download only when GuardDuty marked clean; only GuardDuty may set or remove the scan tag. Keeps $(jq '.Statement|length' <<<"$POL_NOW") existing statement(s)" \
    "$POL_NOW" "$POL_NEW" -- s3api put-bucket-policy --bucket "$BUCKET" --policy "$POL_NEW"

say "B-2 Browser uploads from ricartidrywall.ca (CORS)"
C_NEW=$(jq -c --argjson o "$OUR_CORS" '. as $d | {CORSRules: ($d.CORSRules + [$o[] | select(. as $x | ($d.CORSRules|index([$x]))|not)])}' <<<"$C_NOW")
[[ "$(canon "$C_NEW")" == "$(canon "$C_NOW")" ]] && ok "Production CORS rule in place" || \
  mutate cors "CORS: uploads (PUT) from https://ricartidrywall.ca and https://www.ricartidrywall.ca. Keeps $(jq '.CORSRules|length' <<<"$C_NOW") existing rule(s)" \
    "$C_NOW" "$C_NEW" -- s3api put-bucket-cors --bucket "$BUCKET" --cors-configuration "$C_NEW"

say "B-3 Malware scanning of $PREFIX/ (the existing plan is extended in place; preview/ scanning continues)"
rd '' cloudformation validate-template --template-body "file://$TEMPLATE" >/dev/null; ok "Template valid"
if [[ "$(jq -r .ScanPending <<<"$PSTK")" == true ]]; then ok "Preview stack already scans $PREFIX/"
elif [[ "$MODE" == apply ]]; then
  mapfile -t PP < <(pv_params true)
  deploy pstack "$PV_STACK" Preview "$PSTK" '{"StackStatus":"UPDATE_COMPLETE","ScanPending":"true"}' "${PP[@]}"
  MP=$(plan_view); [[ "$(jq -c '.ProtectedResource.S3Bucket.ObjectPrefixes | sort' <<<"$MP")" == '["pending/","preview/"]' ]] || die "Malware plan prefixes are $(jq -c '.ProtectedResource.S3Bucket.ObjectPrefixes' <<<"$MP")"
  ok "Malware plan now scans preview/ and pending/"
else todo "WOULD: update Preview stack (ScanPending=true; all other parameters unchanged): scanner role gets $PREFIX/, plan prefixes become preview/ + pending/"; fi

say "B-4 Stack $STACK: production upload role (Vercel production only) + table $TABLE"
PARAMS=(BucketName="$BUCKET" TableName="$TABLE" VercelTeamSlug="$TEAM" VercelProjectName="$PROJECT" VercelEnvironment=production KeyPrefix="$PREFIX"
        CreateOidcProvider=false ExistingOidcProviderArn="$OIDC_ARN" CreateBudget=false CreateScanning=false ScanPending=false CreateTable=true BudgetEmail=cris@ricartidrywall.ca)
if [[ "$STACK_STATUS" =~ ^(CREATE|UPDATE)_COMPLETE$ ]]; then ok "Production stack exists (created by Gate B)"
elif [[ "$MODE" == apply ]]; then deploy stack "$STACK" Production null '{"StackStatus":"CREATE_COMPLETE"}' "${PARAMS[@]}"
else todo "WOULD: create stack with: ${PARAMS[*]}"; fi

say "B-5 Vercel values — PRODUCTION environment only"
ROLE_OUT=""; [[ "$(cur stack)" != null ]] && ROLE_OUT=$(stack_out "$STACK" UploadsRoleArn)
cat <<EOF
    RD_UPLOADS_ENABLED = true
    RD_S3_BUCKET       = $BUCKET
    RD_S3_PREFIX       = $PREFIX
    RD_DDB_TABLE       = $TABLE
    RD_DDB_KEY         = enquiryId
    RD_AWS_REGION      = $REGION
    AWS_ROLE_ARN       = ${ROLE_OUT:-$UPLOAD_ROLE_ARN}
    RD_PORTAL_ENABLED  = true
  App secrets: bash $(basename "$0") secrets   (production values, created once, never printed)
EOF
say "Estimated monthly cost (USD, before 13% HST; 1 USD = 1.44 CAD)"
cat <<'EOF'
  Typical (about 50 enquiries, 1.2 GB of files a month): under USD 2 / CAD 2.88. Heavy (20 GB, mostly video): about USD 12 / CAD 17.28.
  New fixed costs: none. The production table and role cost nothing when idle. Budget alerts are warnings, not limits.
  Emergency stop: RD_UPLOADS_ENABLED=false in Vercel (Production), then redeploy.
EOF
if [[ "$MODE" == plan ]]; then say "PLAN finished — nothing was changed."
else say "APPLY finished. Next: bash $(basename "$0") verify   then   bash $(basename "$0") scan-test"; fi
