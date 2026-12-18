#!/usr/bin/env bash
# Offline regression tests for infra/aws/ricarti-gate-a.sh against a stateful fake AWS CLI (no AWS access, synthetic data).
#   bash infra/aws/tests/run-gate-a-tests.sh
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; SCRIPT="$HERE/../ricarti-gate-a.sh"
BKT=ricarti-private-documents-137806983223-ca-central-1-an
PASS=0; FAIL=0
BIN="$(mktemp -d)"; ln -s "$HERE/mock-aws.py" "$BIN/aws"; export PATH="$BIN:$PATH"

# Live configuration seen in CloudShell on 2026-12-18 (rule shapes as reported by the CEO)
LC_LIVE='[{"ID":"Ricarti-Noncurrent-Versions-30-Days","Filter":{},"Status":"Enabled","NoncurrentVersionExpiration":{"NoncurrentDays":30}},
          {"ID":"Ricarti-Abort-Incomplete-Uploads","Filter":{},"Status":"Enabled","Expiration":{"ExpiredObjectDeleteMarker":false},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'
fresh() {  # fresh [LIFECYCLE_JSON]
  export HOME; HOME="$(mktemp -d)"; export MOCKSTATE="$HOME/state.json"; unset MOCK_DENY MOCK_TAMPER MOCK_STACK_ERR
  jq -n --arg b "$BKT" --argjson lc "${1:-$LC_LIVE}" '{buckets: {($b): {
     pab: {BlockPublicAcls:true,IgnorePublicAcls:true,BlockPublicPolicy:true,RestrictPublicBuckets:true},
     own: {Rules:[{ObjectOwnership:"BucketOwnerEnforced"}]},
     enc: {Rules:[{ApplyServerSideEncryptionByDefault:{SSEAlgorithm:"AES256"},BucketKeyEnabled:true}]},
     ver: "Enabled", lc: $lc,
     pol: {Version:"2012-10-17",Statement:[{Sid:"CrisExisting",Effect:"Deny",Principal:"*",Action:"s3:DeleteBucket",Resource:"arn:aws:s3:::\($b)"}]}}}}' >"$MOCKSTATE"
}
st() { jq -c "$1" "$MOCKSTATE"; }
run() { OUT=$(printf '%b' "${2:-}" | bash "$SCRIPT" "$1" 2>&1); RC=$?; }
t() {  # t "name" CONDITION...
  local n="$1"; shift
  if "$@"; then PASS=$((PASS+1)); printf '  PASS  %s\n' "$n"; else FAIL=$((FAIL+1)); printf '  FAIL  %s\n' "$n"; printf '%s\n' "$OUT" | tail -15 | sed 's/^/        | /'; fi
}
has() { grep -qF -- "$1" <<<"$OUT"; }
rc() { [[ "$RC" == "$1" ]]; }
eq() { [[ "$1" == "$2" ]]; }

echo "== d1-check"
fresh; run d1-check
t "D-1: 37 simulator expectations, 0 failures" rc 0
t "D-1: result line" has "D-1 result: 0 check(s) failed"

echo "== plan against the live lifecycle configuration"
fresh; run plan
t "plan succeeds" rc 0
t "abort rule classified as deleting no file data (ExpiredObjectDeleteMarker=false is not an expiration)" has "Ricarti-Abort-Incomplete-Uploads [whole bucket] deletes no file data; aborts unfinished uploads after 1 day(s)"
t "30-day rule classified as old versions only" has "Ricarti-Noncurrent-Versions-30-Days [whole bucket] deletes old versions only"
t "existing 1-day abort rule recognised and kept" has 'cleaned up by existing rule(s) ["Ricarti-Abort-Incomplete-Uploads"] (kept as is)'
t "approval announced for apply" has "WOULD ask your approval (type KEEP)"
t "lifecycle never written" has "Lifecycle configuration: not written by Gate A"
t "encryption kept" has "Default encryption SSE-S3: kept"
t "versioning kept" has "Versioning on"
t "ownership kept" has "ACLs disabled (BucketOwnerEnforced)"
t "public-access block kept" has "Public-access block: all 4 on"
t "plan changes nothing" eq "$(st '.lc_writes // 0')" 0

echo "== lifecycle classification edge cases"
fresh '[{"ID":"x","Filter":{},"Status":"Enabled","Expiration":{"ExpiredObjectDeleteMarker":true},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "ExpiredObjectDeleteMarker=true: orphan markers only, passes" has "removes orphan delete markers (no file data)"
t "  ... and plan succeeds" rc 0
fresh '[{"ID":"del","Filter":{"Prefix":""},"Status":"Enabled","Expiration":{"Days":90}},{"ID":"a","Filter":{},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "Expiration Days on the whole bucket STOPS" has 'Lifecycle rule(s) delete current files in preview/: ["del"]'
t "  ... exit non-zero" rc 1
fresh '[{"ID":"tagdel","Filter":{"Tag":{"Key":"GuardDutyMalwareScanStatus","Value":"THREATS_FOUND"}},"Status":"Enabled","Expiration":{"Days":7}},{"ID":"a","Filter":{},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "tag-filtered expiration still STOPS (conservative)" rc 1
fresh '[{"ID":"other","Filter":{"Prefix":"archive/"},"Status":"Enabled","Expiration":{"Days":30}},{"ID":"a","Filter":{},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "expiration limited to another folder does not affect preview/" rc 0
fresh '[{"ID":"off","Filter":{},"Status":"Disabled","Expiration":{"Days":1}},{"ID":"a","Filter":{},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "disabled expiring rule reported as inactive, passes" has "off [whole bucket] disabled (inactive)"
fresh '[{"ID":"n","Filter":{},"Status":"Enabled","NoncurrentVersionExpiration":{"NoncurrentDays":30}}]'; run plan
t "no abort rule covering preview/: STOPS (Gate A will not write one)" has "No enabled rule aborts unfinished uploads"
t "  ... exit non-zero" rc 1

echo "== apply"
fresh; LC0=$(st '.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].lc'); run apply 'APPLY\nnope\n'
t "approval refused: cancelled" has "Cancelled; nothing was changed"
t "  ... no AWS change at all" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].cors, .stack, .table.Table.GlobalSecondaryIndexes] | map(select(. != null)) | length')" 0
fresh; LC0=$(st '.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].lc'); run apply 'APPLY\nKEEP\n'
t "apply succeeds" rc 0
t "approval recorded with fingerprint" has "Approval recorded (fingerprint"
t "lifecycle configuration byte-for-byte unchanged" eq "$(st '.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].lc')" "$LC0"
t "lifecycle never written (0 writes)" eq "$(st '.lc_writes // 0')" 0
t "pre-existing policy statement kept" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].pol | (.Statement | if type=="array" then .[] else . end) | .Sid] | index("CrisExisting") != null')" true
t "4 Gate A policy statements added" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].pol.Statement[].Sid | select(startswith("RicartiGateA"))] | length')" 4
t "TTL stays disabled" eq "$(st '.ttl.TimeToLiveStatus // "DISABLED"')" '"DISABLED"'
t "every change journaled intent->done->confirmed" eq "$(jq -s '[group_by(.id)[] | select(map(.phase)|index("intent")) | select((map(.phase)|index("confirmed"))|not)] | length' "$HOME/ricarti-gate-a/journal.jsonl")" 0
run verify
t "verify: all checks pass" has "Gate A verified."
t "verify: approved rule recognised" has "approved by you (fingerprint"
t "verify: no lifecycle rule written by Gate A" has "PASS  Lifecycle configuration: no rule written by Gate A"
run apply 'APPLY\n'
t "second apply: nothing to change, no new approval needed" rc 0
t "  ... no second approval prompt" eq "$(grep -c 'Approval recorded' <<<"$OUT")" 0
jq --arg b "$BKT" '.buckets[$b].lc[0].NoncurrentVersionExpiration.NoncurrentDays=1' "$MOCKSTATE" >"$MOCKSTATE.n" && mv "$MOCKSTATE.n" "$MOCKSTATE"
run verify
t "verify FAILS if the approved old-version rule is changed later (30 -> 1 day)" has "not approved, or changed since approval"
t "  ... exit non-zero" rc 1

if [[ "${MOCK_NORMALIZE:-1}" == 1 ]]; then
echo "== recovery from the v3.1 stop on 2026-12-18 (AWS returned the policy normalized)"
V31="$(mktemp)"; git -C "$HERE" show 68259c4:infra/aws/ricarti-gate-a.sh >"$V31"
fresh; OUT=$(printf 'APPLY\nKEEP\n' | bash "$V31" apply 2>&1); RC=$?
t "v3.1 reproduces the live stop" has "policy: AWS does not show the expected value after the change"
POL1=$(st '.buckets["'"$BKT"'"].pol')
run plan
t "v3.2 reconciles the interrupted policy change as completed (no rewrite)" has "policy: change had completed; recorded as done"
t "  ... plan then sees the statements in place" has "Bucket policy statements in place"
t "  ... policy unchanged by plan" eq "$(st '.buckets["'"$BKT"'"].pol')" "$POL1"
run apply 'APPLY\n'
t "v3.2 apply completes the remaining steps" has "APPLY finished"
t "  ... v3.1 retention approval still valid (no second prompt)" eq "$(grep -c 'Approval recorded' <<<"$OUT")" 0
t "  ... policy not rewritten" eq "$(st '.buckets["'"$BKT"'"].pol')" "$POL1"
t "  ... stack and index created" eq "$(st '[.stack, (.table.Table.GlobalSecondaryIndexes|length)]')" '[true,1]'
run verify
t "  ... verify passes" has "Gate A verified."
run rollback 'ROLLBACK\n'
t "  ... rollback removes only Gate A statements from the normalized policy" eq "$(st '[.buckets["'"$BKT"'"].pol | (.Statement | if type=="array" then .[] else . end) | .Sid]')" '["CrisExisting"]'
fresh; OUT=$(printf 'APPLY\nKEEP\n' | bash "$V31" apply 2>&1)
jq --arg b "$BKT" '(.buckets[$b].pol.Statement[] | select(.Sid=="RicartiGateAPreviewNoScanTagOnWrite") | .Condition."ForAnyValue:StringEquals"."s3:RequestObjectTagKeys") = "OtherTag"' "$MOCKSTATE" >"$MOCKSTATE.n" && mv "$MOCKSTATE.n" "$MOCKSTATE"
run plan
t "genuine difference in a Gate A statement is NOT masked: reconciliation stops" has "policy is neither its previous nor its intended value"
t "  ... exit non-zero, nothing written" rc 1
rm -f "$V31"
fi

echo "== drift detection immediately before writes"
fresh; export MOCK_TAMPER=get-bucket-cors:2:cors; run apply 'APPLY\nKEEP\n'; unset MOCK_TAMPER
t "console change between read and write: stops" has "cors changed in AWS after this run read it"
t "  ... the console rule is not overwritten" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].cors[].ID]')" '["console-rule"]'
t "  ... drift journaled, no intent written for cors" eq "$(jq -s '[.[] | select(.target=="cors") | .phase]' "$HOME/ricarti-gate-a/journal.jsonl" | jq -c .)" '["drift"]'
fresh; export MOCK_TAMPER=get-bucket-policy:3:policy; run apply 'APPLY\nKEEP\n'; unset MOCK_TAMPER
t "bucket policy changed mid-run: stops, nothing overwritten" has "policy changed in AWS after this run read it"
t "  ... console statement still present, no Gate A statement" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].pol | (.Statement | if type=="array" then .[] else . end) | .Sid]')" '["CrisExisting","ConsoleAdded"]'

echo "== fail closed"
fresh; export MOCK_DENY=get-bucket-cors; run plan; unset MOCK_DENY
t "AccessDenied on a read is not treated as 'not configured'" has "AWS read failed (AccessDenied)"
t "  ... exit 2" rc 2
fresh; export MOCK_STACK_ERR=1; run plan; unset MOCK_STACK_ERR
t "ValidationError that is not 'does not exist' stops" has "AWS read failed (ValidationError)"
fresh; export MOCK_DENY=get-bucket-lifecycle-configuration; run plan; unset MOCK_DENY
t "lifecycle read denied: stops" rc 2

echo "== interrupted run, lock, pre-existing stacks"
fresh; run apply 'APPLY\nKEEP\n'
jq -nc --arg c "$(st '.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].cors')" '{seq:999,mode:"apply",phase:"intent",id:"apply-x-999",target:"cors",before:{CORSRules:[]},after:{CORSRules:($c|fromjson)},ident:""}' >>"$HOME/ricarti-gate-a/journal.jsonl"
run plan
t "open intent whose change happened: recorded as recovered" has "cors: change had completed; recorded as done"
( exec 9>"$HOME/ricarti-gate-a/.lock"; flock 9; sleep 3 ) & sleep 0.5; run plan; wait
t "second concurrent run blocked by the lock" has "Another run of this script is in progress"
fresh; jq '.stack=true | .stackstatus="ROLLBACK_COMPLETE" | .roles=["ricarti-website-uploads-preview","ricarti-guardduty-s3-malware-scan"]' "$MOCKSTATE" >"$MOCKSTATE.n" && mv "$MOCKSTATE.n" "$MOCKSTATE"
run apply 'APPLY\nKEEP\n'
t "pre-existing ROLLBACK_COMPLETE stack: stops, not deleted" has "exists but was not created by this script"
t "  ... stack still there" eq "$(st '.stack')" true

echo "== scan-test cleanup"
fresh; run apply 'APPLY\nKEEP\n'; run scan-test 'TEST\n'
t "scan-test: all checks pass" has "Result: 0 check(s) failed"
t "  ... synthetic files removed and confirmed" has "fully removed"
t "  ... no object left" eq "$(st '.objects | length')" 0
export MOCK_DENY=put-object-tagging; jq '.calls={}' "$MOCKSTATE" >"$MOCKSTATE.n" && mv "$MOCKSTATE.n" "$MOCKSTATE"
export MOCK_DENY=get-object-tagging; run scan-test 'TEST\n'; unset MOCK_DENY
t "scan-test stopped mid-way: cleanup still ran" has "fully removed"
t "  ... no object left" eq "$(st '.objects | length')" 0

echo "== rollback"
fresh; run apply 'APPLY\nKEEP\n'
jq '.previewfiles=true | .drift="DRIFTED"' "$MOCKSTATE" >"$MOCKSTATE.n" && mv "$MOCKSTATE.n" "$MOCKSTATE"
run rollback 'ROLLBACK\n'
t "drifted stack kept" has "stack has drifted"
t "quarantine statements kept while preview/ holds versions" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].pol.Statement[].Sid | select(startswith("RicartiGateA"))] | length')" 4
t "lifecycle untouched" eq "$(st '.lc_writes // 0')" 0
t "versioning, encryption, ownership, public-access block kept" eq "$(st '.buckets["ricarti-private-documents-137806983223-ca-central-1-an"] | [.ver, .enc.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm, .own.Rules[0].ObjectOwnership, ([.pab[]]|all)]' )" '["Enabled","AES256","BucketOwnerEnforced",true]'
jq '.previewfiles=false | .drift="IN_SYNC"' "$MOCKSTATE" >"$MOCKSTATE.n" && mv "$MOCKSTATE.n" "$MOCKSTATE"
run rollback 'ROLLBACK\n'
t "in sync and empty: stack deleted" eq "$(st '.stack // false')" false
t "  ... only Gate A statements removed, pre-existing kept" eq "$(st '[.buckets["ricarti-private-documents-137806983223-ca-central-1-an"].pol | (.Statement | if type=="array" then .[] else . end) | .Sid]')" '["CrisExisting"]'
t "  ... lifecycle still untouched" eq "$(st '.lc_writes // 0')" 0
t "  ... table index removed, table kept" eq "$(st '.table.Table.GlobalSecondaryIndexes // "none"')" '"none"'

echo "== secrets"
fresh; run secrets; run secrets
t "secrets created once, never regenerated" has "NOT regenerated"
t "  ... values never printed" eq "$(grep -c 'RD_UPLOAD_SESSION_SECRET=' <<<"$OUT")" 0

rm -rf "$BIN"
echo; echo "Gate A offline regression: $PASS passed, $FAIL failed"
[[ $FAIL == 0 ]]
