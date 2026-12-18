#!/usr/bin/env bash
# Offline regression tests for infra/aws/ricarti-gate-b.sh against a stateful fake AWS CLI (no AWS access, synthetic data).
#   bash infra/aws/tests/run-gate-b-tests.sh
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; SCRIPT="$HERE/../ricarti-gate-b.sh"
BKT=ricarti-private-documents-137806983223-ca-central-1-an
PV_ID="arn:aws:cloudformation:ca-central-1:137806983223:stack/ricarti-website-uploads-preview/gate-a"
PASS=0; FAIL=0
BIN="$(mktemp -d)"; ln -s "$HERE/mock-aws-gateb.py" "$BIN/aws"; export PATH="$BIN:$PATH"
LC_LIVE='[{"ID":"Ricarti-Noncurrent-Versions-30-Days","Filter":{},"Status":"Enabled","NoncurrentVersionExpiration":{"NoncurrentDays":30}},
          {"ID":"Ricarti-Abort-Incomplete-Uploads","Filter":{},"Status":"Enabled","Expiration":{"ExpiredObjectDeleteMarker":false},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'
NJ='def nj: walk(if type=="array" and length==1 and (.[0]|type) != "object" then .[0] else . end); nj'
gate_stmts() {  # independent copy of the protections, as AWS returns them (normalized)
  jq -nc --arg b "$BKT" --arg p "$1" --arg n "$2" --arg s "arn:aws:iam::137806983223:role/ricarti-guardduty-s3-malware-scan" --arg k GuardDutyMalwareScanStatus '[
 {Sid:"\($n)TlsOnly",Effect:"Deny",Principal:"*",Action:"s3:*",Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{Bool:{"aws:SecureTransport":"false"}}},
 {Sid:"\($n)DownloadOnlyWhenClean",Effect:"Deny",Principal:"*",Action:["s3:GetObject","s3:GetObjectVersion"],Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{StringNotEquals:{"s3:ExistingObjectTag/\($k)":"NO_THREATS_FOUND"},ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"\($n)OnlyScannerTags",Effect:"Deny",Principal:"*",Action:["s3:PutObjectTagging","s3:PutObjectVersionTagging","s3:DeleteObjectTagging","s3:DeleteObjectVersionTagging"],Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{ArnNotEquals:{"aws:PrincipalArn":$s}}},
 {Sid:"\($n)NoScanTagOnWrite",Effect:"Deny",Principal:"*",Action:"s3:PutObject",Resource:"arn:aws:s3:::\($b)/\($p)/*",Condition:{"ForAnyValue:StringEquals":{"s3:RequestObjectTagKeys":[$k]},ArnNotEquals:{"aws:PrincipalArn":$s}}}]' | jq -c "[.[] | $NJ]"
}
GA=$(gate_stmts preview RicartiGateAPreview); GB=$(gate_stmts pending RicartiGateBPending)
PV_CORS='{"ID":"ricarti-preview-uploads","AllowedMethods":["PUT"],"AllowedHeaders":["content-type"],"ExposeHeaders":["ETag"],"MaxAgeSeconds":3000,"AllowedOrigins":["https://ricarti-drywall-website-*-ricarti.vercel.app"]}'
fresh() {  # fresh [LIFECYCLE_JSON]   the state Gate A v3.4 left in the account (verified 2026-12-18)
  export HOME; HOME="$(mktemp -d)"; export MOCKSTATE="$HOME/state.json"
  unset MOCK_DENY MOCK_TAMPER MOCK_DEPLOY_FAIL MOCK_WIDE_ROLE
  jq -n --arg b "$BKT" --argjson lc "${1:-$LC_LIVE}" --argjson ga "$GA" --argjson cors "$PV_CORS" --arg id "$PV_ID" '{
    buckets: {($b): {pab:{BlockPublicAcls:true,IgnorePublicAcls:true,BlockPublicPolicy:true,RestrictPublicBuckets:true},
      own:{Rules:[{ObjectOwnership:"BucketOwnerEnforced"}]}, enc:{Rules:[{ApplyServerSideEncryptionByDefault:{SSEAlgorithm:"AES256"},BucketKeyEnabled:true}]},
      ver:"Enabled", lc:$lc, cors:[$cors],
      pol:{Version:"2012-10-17",Statement:([{Sid:"CrisExisting",Effect:"Deny",Principal:"*",Action:"s3:DeleteBucket",Resource:"arn:aws:s3:::\($b)"}] + $ga)}}},
    stacks: {"ricarti-website-uploads-preview": {StackId:$id, StackStatus:"CREATE_COMPLETE", Parameters:{BucketName:$b, TableName:"ricarti-enquiries-preview",
      VercelTeamSlug:"ricarti", VercelProjectName:"ricarti-drywall-website", VercelEnvironment:"preview", KeyPrefix:"preview", CreateOidcProvider:"true",
      ExistingOidcProviderArn:"", CreateBudget:"true", BudgetEmail:"cris@ricartidrywall.ca"}}},
    tables: {"ricarti-enquiries-preview": {}}, oidc: true, objects: {}, items: {}}' >"$MOCKSTATE"
  mkdir -p "$HOME/ricarti-gate-a"
  jq -nc --arg id "$PV_ID" '{seq:9,mode:"apply",phase:"confirmed",id:"apply-x-9",target:"stack",before:null,after:{},ident:$id}' >"$HOME/ricarti-gate-a/journal.jsonl"
}
st() { jq -c "$1" "$MOCKSTATE"; }
put() { local t; t=$(mktemp); jq "$1" "$MOCKSTATE" >"$t" && mv "$t" "$MOCKSTATE"; }
run() { OUT=$(printf '%b' "${2:-}" | bash "$SCRIPT" $1 2>&1); RC=$?; }
t() { local n="$1"; shift
  if "$@"; then PASS=$((PASS+1)); printf '  PASS  %s\n' "$n"; else FAIL=$((FAIL+1)); printf '  FAIL  %s\n' "$n"; printf '%s\n' "$OUT" | tail -15 | sed 's/^/        | /'; fi; }
has() { grep -qF -- "$1" <<<"$OUT"; }
hasnt() { ! grep -qF -- "$1" <<<"$OUT"; }
rc() { [[ "$RC" == "$1" ]]; }
eq() { [[ "$1" == "$2" ]]; }
snap() { jq -cS 'del(.calls)' "$MOCKSTATE"; }
apply_ok() { run apply 'APPLY\nKEEP\n'; }
pol_has_all() { jq -e --argjson w "$1" '.buckets[].pol.Statement as $s | [$w[] | select(. as $x | $s | index([$x]))] | length == ($w|length)' "$MOCKSTATE" >/dev/null; }
pol_has_none() { jq -e --argjson w "$1" '.buckets[].pol.Statement as $s | [$w[] | select(. as $x | $s | index([$x]))] | length == 0' "$MOCKSTATE" >/dev/null; }

echo "== plan on the state Gate A left (read-only)"
fresh; S0=$(snap); run plan
t "plan succeeds" rc 0
t "Gate A foundation recognised" has "Gate A foundation: Preview stack CREATE_COMPLETE, created by Gate A"
t "Gate A protections recognised and kept" has "Gate A protections for preview/ in place (kept unchanged)"
t "existing malware plan extended, never replaced" has 'it is extended, never replaced'
t "WOULD add pending/ protections" has "WOULD: Bucket policy for pending/"
t "WOULD add production CORS" has "WOULD: CORS: uploads (PUT) from https://ricartidrywall.ca and https://www.ricartidrywall.ca"
t "WOULD extend scanning in place" has "WOULD: update Preview stack (ScanPending=true; all other parameters unchanged)"
t "WOULD create production stack with reused OIDC, no budget, no 2nd plan, new table" has "CreateOidcProvider=false ExistingOidcProviderArn=arn:aws:iam::137806983223:oidc-provider/oidc.vercel.com/ricarti CreateBudget=false CreateScanning=false ScanPending=false CreateTable=true"
t "KEEP approval announced (30-day old-version rule also covers pending/)" has "WOULD ask your approval (type KEEP)"
t "existing 1-day abort rule covers pending/" has 'cleaned up by existing rule(s) ["Ricarti-Abort-Incomplete-Uploads"]'
t "Vercel production values listed" has "RD_S3_PREFIX       = pending"
t "plan changes nothing" eq "$(snap)" "$S0"
t "no secrets printed" hasnt "RD_UPLOAD_SESSION_SECRET="

echo "== preflight stops (nothing changed)"
fresh; rm "$HOME/ricarti-gate-a/journal.jsonl"; S0=$(snap); run plan
t "no Gate A journal: stops" has "Gate A journal not found"; t "  ... unchanged" eq "$(snap)" "$S0"
fresh; put '.tables["ricarti-enquiries"]={}'; S0=$(snap); run apply 'APPLY\nKEEP\n'
t "production table already exists outside Gate B: stops, never adopted" has "already exists outside Gate B"; t "  ... unchanged" eq "$(snap)" "$S0"
fresh; put '.stacks["ricarti-website-uploads-production"]={StackId:"arn:other",StackStatus:"CREATE_COMPLETE",Parameters:{VercelEnvironment:"production",KeyPrefix:"pending",TableName:"x",CreateScanning:"false"}}'; run apply 'APPLY\nKEEP\n'
t "production stack not created by Gate B: stops, not touched" has "exists but was not created by this script"
fresh; put '.buckets[].pol.Statement |= .[0:3]'; S0=$(snap); run plan
t "Gate A protections incomplete: stops" has "Gate A protections for preview/ are not all in place"; t "  ... unchanged" eq "$(snap)" "$S0"
fresh; put '.stacks["ricarti-website-uploads-preview"].StackId="arn:different"'; run plan
t "Preview stack not the one Gate A created: stops" has "Preview stack is not the one Gate A created"
fresh '[{"ID":"del","Filter":{"Prefix":"pen"},"Status":"Enabled","Expiration":{"Days":30}},{"ID":"a","Filter":{},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "lifecycle rule deleting current files in pending/: stops" has 'Lifecycle rule(s) delete current files in pending/: ["del"]'; t "  ... exit 1" rc 1
fresh '[{"ID":"other","Filter":{"Prefix":"archive/"},"Status":"Enabled","Expiration":{"Days":30}},{"ID":"a","Filter":{},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "expiration limited to another folder: passes" rc 0
fresh '[{"ID":"a","Filter":{"Prefix":"preview/"},"Status":"Enabled","AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]'; run plan
t "no abort rule reaching pending/: stops" has "No enabled rule aborts unfinished uploads in pending/"
fresh; put '.buckets[].cors += [{"ID":"open","AllowedMethods":["PUT"],"AllowedOrigins":["*"]}]'; run plan
t "another CORS rule allows writes from anywhere: stops" has 'CORS rule(s) allow writes from anywhere: ["open"]'
fresh; put '.buckets[].pol.Statement += [{"Sid":"Leak","Effect":"Allow","Principal":"*","Action":"s3:GetObject","Resource":"arn:aws:s3:::x/*"}]'; run plan
t "policy grants outside access: stops" has 'Policy statements grant outside access: ["Leak"]'
fresh; export MOCK_DENY=get-bucket-cors; run plan; unset MOCK_DENY
t "access denied on a read: fails closed (exit 2)" rc 2; t "  ... names the failing read" has "AWS read failed (AccessDenied)"
fresh; put '.stacks["ricarti-website-uploads-preview"].StackStatus="UPDATE_IN_PROGRESS"'; run plan
t "Preview stack busy: stops" has "Preview stack ricarti-website-uploads-preview is UPDATE_IN_PROGRESS"

echo "== apply"
fresh; S0=$(snap); run apply 'no\n'
t "apply without typing APPLY cancels" has "Cancelled"; t "  ... unchanged" eq "$(snap)" "$S0"
fresh; S0=$(snap); run apply 'APPLY\nno\n'
t "declining KEEP cancels before any change" has "Cancelled; nothing was changed"; t "  ... unchanged" eq "$(snap)" "$S0"
fresh; apply_ok
t "apply succeeds" rc 0
t "KEEP approval recorded with fingerprint" has "Approval recorded (fingerprint"
t "pending/ protections added (all 4, exact)" pol_has_all "$GB"
t "Gate A protections untouched" pol_has_all "$GA"
t "owner's own statement kept" eq "$(st '[.buckets[].pol.Statement[] | select(.Sid=="CrisExisting")] | length')" 1
t "policy has exactly 9 statements" eq "$(st '.buckets[].pol.Statement | length')" 9
t "CORS: Preview rule kept + production rule added" eq "$(st '[.buckets[].cors[].ID]')" '["ricarti-preview-uploads","ricarti-production-uploads"]'
t "production CORS origins exactly the two site hosts" eq "$(st '.buckets[].cors[1].AllowedOrigins')" '["https://ricartidrywall.ca","https://www.ricartidrywall.ca"]'
t "Preview stack: ScanPending=true" eq "$(st '.stacks["ricarti-website-uploads-preview"].Parameters.ScanPending')" '"true"'
t "Preview update passes ONLY the 3 new parameters (all others reused)" eq "$(st '[.deploys[] | select(.stack=="ricarti-website-uploads-preview") | .params | keys][0]')" '["CreateScanning","CreateTable","ScanPending"]'
t "Preview stack: OIDC provider stays owned (CreateOidcProvider=true kept)" eq "$(st '.stacks["ricarti-website-uploads-preview"].Parameters.CreateOidcProvider')" '"true"'
t "Preview stack: budget kept, folder/table/environment unchanged" eq "$(st '.stacks["ricarti-website-uploads-preview"].Parameters | [.CreateBudget,.KeyPrefix,.TableName,.VercelEnvironment,.CreateScanning,.CreateTable]')" '["true","preview","ricarti-enquiries-preview","preview","true","false"]'
t "Preview stack keeps tag Environment=Preview" eq "$(st '[.deploys[] | select(.stack=="ricarti-website-uploads-preview") | .tags[2]][0]')" '"Environment=Preview"'
t "production stack created with production parameters" eq "$(st '.stacks["ricarti-website-uploads-production"].Parameters | [.VercelEnvironment,.KeyPrefix,.TableName,.CreateOidcProvider,.CreateBudget,.CreateScanning,.CreateTable]')" '["production","pending","ricarti-enquiries","false","false","false","true"]'
t "production stack tagged Environment=Production" eq "$(st '[.deploys[] | select(.stack=="ricarti-website-uploads-production") | .tags[2]][0]')" '"Environment=Production"'
t "production table created" eq "$(st '.tables | has("ricarti-enquiries")')" true
t "malware plan now preview/ + pending/" has "Malware plan now scans preview/ and pending/"
t "lifecycle never written" eq "$(st '.lc_writes // 0')" 0
t "exactly 2 bucket writes (policy, CORS)" eq "$(st '.bucket_writes')" 2
t "exactly 2 stack deployments" eq "$(st '.deploys | length')" 2
t "real production role ARN shown" has "AWS_ROLE_ARN       = arn:aws:iam::137806983223:role/ricarti-website-uploads-production"
J=$(cat "$HOME/ricarti-gate-b/journal.jsonl")
t "journal: 4 confirmed changes" eq "$(jq -s '[.[] | select(.phase=="confirmed")] | length' <<<"$J")" 4
t "journal: both StackIds recorded" eq "$(jq -s '[.[] | select(.phase=="confirmed" and (.target=="stack" or .target=="pstack")) | .ident | length > 0] | all' <<<"$J")" true
t "journal: nothing secret" eq "$(grep -c 'SECRET' <<<"$J")" 0
S1=$(snap); run apply 'APPLY\n'
t "second apply: nothing to do" rc 0
t "  ... no new writes or deployments" eq "$(jq -cS 'del(.calls)' "$MOCKSTATE")" "$S1"
t "  ... KEEP not asked again (fingerprint unchanged)" has "approved by you for pending/ (fingerprint"

echo "== apply with AWS normalization off (exact JSON) and drift"
fresh; export MOCK_NORMALIZE=0; apply_ok; t "apply works without normalization" rc 0; run verify; t "  ... verify 0 failures" has "Result: 0 check(s) failed"; unset MOCK_NORMALIZE
fresh; export MOCK_TAMPER=get-bucket-policy:2:policy; S0=$(snap); apply_ok; unset MOCK_TAMPER
t "console change between read and write: stops" has "changed in AWS after this run read it"
t "  ... policy not overwritten (console statement kept, no Gate B statements)" eq "$(st '[.buckets[].pol.Statement[] | select(.Sid=="ConsoleAdded" or (.Sid|startswith("RicartiGateB")))] | map(.Sid)')" '["ConsoleAdded"]'
t "  ... drift journaled" eq "$(jq -s '[.[] | select(.phase=="drift")] | length' "$HOME/ricarti-gate-b/journal.jsonl")" 1
run plan; t "  ... a new plan shows the console statement as kept" rc 0

echo "== failed deployment and recovery"
fresh; export MOCK_DEPLOY_FAIL=ricarti-website-uploads-production; apply_ok; unset MOCK_DEPLOY_FAIL
t "failed production stack: stops with AWS reason" has "WebsiteUploadsRole: mock failure"
t "  ... stack NOT deleted automatically" eq "$(st '.stacks["ricarti-website-uploads-production"].StackStatus')" '"ROLLBACK_COMPLETE"'
t "  ... journaled as failed" eq "$(jq -s '[.[] | select(.phase=="failed" and .target=="stack")] | length' "$HOME/ricarti-gate-b/journal.jsonl")" 1
apply_ok
t "  ... rerun stops on ROLLBACK_COMPLETE, never deletes it" has "is ROLLBACK_COMPLETE. It is never deleted automatically"
fresh; export MOCK_DEPLOY_FAIL=ricarti-website-uploads-preview; apply_ok; unset MOCK_DEPLOY_FAIL
t "failed scanning update: stops before the production stack" eq "$(st '.stacks | has("ricarti-website-uploads-production")')" false
t "  ... Preview parameters unchanged (AWS rolled back)" eq "$(st '.stacks["ricarti-website-uploads-preview"].Parameters.ScanPending')" null

echo "== interrupted run (reconciliation)"
fresh; apply_ok; J="$HOME/ricarti-gate-b/journal.jsonl"
# simulate: CORS change journaled as intent, AWS applied it, the session ended before 'done'
jq -c 'select(.target=="cors" and .phase=="intent") | .id="apply-crash-1" | .seq=99' "$J" >>"$J"
run plan
t "write that completed is recorded as recovered" has "cors: change had completed; recorded as done"
fresh; J="$HOME/ricarti-gate-b/journal.jsonl"; mkdir -p "$(dirname "$J")"
jq -nc --argjson c "$PV_CORS" '{seq:1,mode:"apply",phase:"intent",id:"apply-crash-2",target:"cors",before:{CORSRules:[$c]},after:{CORSRules:[$c,{ID:"ricarti-production-uploads"}]},ident:""}' >"$J"
run plan
t "write that never happened is recorded as not done" has "cors: change never happened; recorded as not done"
fresh; J="$HOME/ricarti-gate-b/journal.jsonl"; mkdir -p "$(dirname "$J")"
jq -nc '{seq:1,mode:"apply",phase:"intent",id:"apply-crash-3",target:"cors",before:{CORSRules:[]},after:{CORSRules:[{ID:"zzz"}]},ident:""}' >"$J"
run plan
t "neither state: stops for manual review" has "neither its previous nor its intended value"

echo "== verify"
fresh; apply_ok; run verify
t "verify after apply: 0 failures" has "Result: 0 check(s) failed"; t "  ... exit 0" rc 0
t "isolation simulated: production role denied preview/" has "PASS  ISOLATION: production role cannot read preview/ even when clean (got implicitDeny)"
t "isolation simulated: Preview role denied pending/" has "PASS  ISOLATION: Preview role cannot write pending/ (got implicitDeny)"
t "isolation simulated: tables separated" has "PASS  ISOLATION: production role cannot read the Preview table (got implicitDeny)"
t "scanner reads unscanned production uploads" has "PASS  Scanner can read an unscanned production upload (got allowed)"
t "infected production files undownloadable" has "PASS  Production role cannot read an infected file (got explicitDeny)"
t "production trust: exact production sub" has "PASS  ricarti-website-uploads-production: trusted only by this project's PRODUCTION deployments"
t "Preview trust unchanged" has "PASS  ricarti-website-uploads-preview: trusted only by this project's Preview deployments"
t "plan covers both folders" has "PASS  Malware plan ACTIVE on exactly preview/ and pending/"
t "both tables: deletion protection, PITR, no TTL" eq "$(grep -cE 'PASS  ricarti-enquiries(-preview)?: (deletion protection on|point-in-time recovery on|TTL NOT enabled)' <<<"$OUT")" 6
t "production table retained if the stack is deleted" has "PASS  Production table belongs to the production stack (retained if the stack is deleted)"
export MOCK_WIDE_ROLE=1; run verify; unset MOCK_WIDE_ROLE
t "too-wide production role: isolation FAILS" has "[FAIL]"; t "  ... named" has "ISOLATION: production role cannot write preview/"; t "  ... exit 1" rc 1
put '.plan_override=["preview/"]'; run verify; put 'del(.plan_override)'
t "plan missing pending/: FAILS" rc 1
put '.buckets[].cors |= .[0:1]'; run verify
t "production CORS rule missing: FAILS" has "[FAIL]"; apply_ok; run verify; t "  ... apply restores it, verify passes" rc 0
fresh; run verify; t "verify before apply: fails (exit 1)" rc 1

echo "== scan-test on pending/"
fresh; apply_ok; run scan-test 'TEST\n'
t "scan-test passes" rc 0
t "clean file tagged by GuardDuty in pending/" has "PASS  GuardDuty scans pending/: clean file tagged NO_THREATS_FOUND"
t "infected file undownloadable" has "PASS  Infected file cannot be downloaded"
t "forged clean tag on upload refused" has "PASS  Upload with a forged clean tag is refused"
t "synthetic files removed, every version confirmed" has "fully removed"
t "  ... nothing left in pending/" eq "$(st '[.objects | keys[] | select(startswith("pending/"))] | length')" 0
fresh; run scan-test 'TEST\n'; t "scan-test before apply: refused" has "Run apply and verify first"

echo "== secrets"
fresh; run secrets
t "secrets created" has "Created once:"; F="$HOME/ricarti-gate-b/secrets/vercel-production.env"
t "  ... file mode 600" eq "$(stat -c %a "$F")" 600
t "  ... values never printed" eq "$(grep -c "$(sed -n 's/^CRON_SECRET=//p' "$F")" <<<"$OUT")" 0
t "  ... two 48-character values" eq "$(grep -cE '^(RD_UPLOAD_SESSION_SECRET|CRON_SECRET)=[A-Za-z0-9]{48}$' "$F")" 2
H=$(sha256sum "$F"); run secrets
t "  ... second run does NOT regenerate" eq "$(sha256sum "$F")" "$H"; t "  ... says so" has "NOT regenerated"

echo "== files-report and purge (retention and cleanup procedure)"
seed() { put '.objects += {
  "pending/RD-261218-ABCD2/01-plans.pdf":{"versions":["v1"],"markers":[],"tag":"NO_THREATS_FOUND","size":2097152,"at":"2026-12-18T09:00:00Z"},
  "pending/RD-261218-ABCD2/02-photo.jpg":{"versions":["v1","v2"],"markers":[],"tag":"NO_THREATS_FOUND","size":1048576,"at":"2026-12-18T09:00:00Z"},
  "preview/RD-261201-ZZZZ9/01-old.pdf":{"versions":["v1"],"markers":["m1"],"tag":"NO_THREATS_FOUND","size":10,"at":"2026-12-01T09:00:00Z"},
  "preview/RD-261218-58QPD/01-test.pdf":{"versions":["v1"],"markers":[],"tag":"NO_THREATS_FOUND","size":10,"at":"2026-12-18T09:00:00Z"}}
  | .items += {"ricarti-enquiries|ENQ#RD-261218-ABCD2|META":{"status":"notified"},"ricarti-enquiries|ENQ#RD-261218-ABCD2|FILE#01":{"status":"uploaded"},
     "ricarti-enquiries|ENQ#RD-261218-ABCD2|FILE#02":{"status":"uploaded"},"ricarti-enquiries|LIST#RD-261218-ABCD2|ENQ":{"status":"x"},
     "ricarti-enquiries-preview|ENQ#RD-261201-ZZZZ9|META":{"status":"draft"},"ricarti-enquiries-preview|ENQ#RD-261201-ZZZZ9|FILE#01":{"status":"uploaded"},
     "ricarti-enquiries-preview|ENQ#RD-261218-58QPD|META":{"status":"received"},"ricarti-enquiries-preview|ENQ#OTHER|META":{"status":"received"}}'; }
fresh; apply_ok; seed; S0=$(snap); run files-report
t "report runs read-only" rc 0; t "  ... unchanged" eq "$(snap)" "$S0"
t "submitted production enquiry classified" has "RD-261218-ABCD2"
t "  ... with status notified and class submitted" eq "$(grep 'RD-261218-ABCD2' <<<"$OUT" | grep -c 'notified.*submitted')" 1
t "unsubmitted 17-day-old Preview upload flagged ABANDONED" eq "$(grep 'RD-261201-ZZZZ9' <<<"$OUT" | grep -c 'ABANDONED')" 1
t "file names never shown" hasnt "plans.pdf"
run 'purge pending RD-261218-ABCD2' 'RD-261218-ABCD2\n'
t "purge of a SUBMITTED enquiry needs the stronger phrase" has "Cancelled; nothing was deleted"; t "  ... unchanged" eq "$(snap)" "$S0"
run 'purge pending RD-bad' ''; t "invalid reference refused" has "Not a valid reference"
run 'purge other RD-261218-ABCD2' ''; t "unknown folder refused" has "Use: purge <preview|pending>"
run 'purge preview RD-261201-ZZZZ9' 'RD-261201-ZZZZ9\n'
t "purge of an abandoned upload succeeds" rc 0
t "  ... all versions and delete markers removed" eq "$(st '[.objects | keys[] | select(startswith("preview/RD-261201-ZZZZ9/"))] | length')" 0
t "  ... its records removed (META + FILE#01)" has "Records: 2 deleted from ricarti-enquiries-preview"
t "  ... other enquiries untouched" eq "$(st '[.objects | keys[] | select(startswith("preview/RD-261218-58QPD/") or startswith("pending/"))] | length')" 3
t "  ... no record of that enquiry left" eq "$(st '.items | keys | map(select(contains("ZZZZ9"))) | length')" 0
t "  ... other enquiries' records untouched" eq "$(st '.items | keys | map(select(contains("58QPD") or contains("OTHER") or contains("ABCD2"))) | length')" 6
t "  ... journaled" eq "$(jq -s '[.[] | select(.phase=="purge-done")] | length' "$HOME/ricarti-gate-b/journal.jsonl")" 1
run 'purge pending RD-261218-ABCD2' 'DELETE SUBMITTED RD-261218-ABCD2\n'
t "purge of a submitted enquiry with the stronger phrase" rc 0
t "  ... 3 versions removed" has "Files: 3 version(s)/marker(s) deleted"
t "  ... META, 2 FILE and LIST records removed" has "Records: 4 deleted from ricarti-enquiries"
t "  ... production table itself kept" eq "$(st '.tables | has("ricarti-enquiries")')" true
run plan; t "purge entries never confuse reconciliation" rc 0

echo "== rollback"
fresh; apply_ok; seed; run rollback 'no\n'; t "rollback needs typed ROLLBACK" has "Cancelled"
run rollback 'ROLLBACK\n'
t "rollback with files still in pending/ succeeds" rc 0
t "  ... production stack deleted" eq "$(st '.stacks | has("ricarti-website-uploads-production")')" false
t "  ... production table RETAINED" eq "$(st '.tables | has("ricarti-enquiries")')" true
t "  ... scanning of pending/ KEPT while files remain" eq "$(st '.stacks["ricarti-website-uploads-preview"].Parameters.ScanPending')" '"true"'
t "  ... pending/ protections KEPT while files remain" pol_has_all "$GB"
t "  ... production CORS rule removed" eq "$(st '[.buckets[].cors[].ID]')" '["ricarti-preview-uploads"]'
t "  ... kept items listed" has "KEPT: pending/ protections"
t "  ... files untouched" eq "$(st '[.objects | keys[] | select(startswith("pending/"))] | length')" 2
t "  ... lifecycle never written" eq "$(st '.lc_writes // 0')" 0
put '.objects |= with_entries(select(.key|startswith("pending/")|not))'; run rollback 'ROLLBACK\n'
t "second rollback once pending/ is empty" rc 0
t "  ... scanning of pending/ reverted (OIDC/budget parameters kept)" eq "$(st '.stacks["ricarti-website-uploads-preview"].Parameters | [.ScanPending,.CreateOidcProvider,.CreateBudget]')" '["false","true","true"]'
t "  ... pending/ protections removed" pol_has_none "$GB"
t "  ... Gate A protections and owner statement intact" eq "$(st '.buckets[].pol.Statement | length')" 5
t "  ... Preview CORS intact" eq "$(st '[.buckets[].cors[].ID]')" '["ricarti-preview-uploads"]'
fresh; apply_ok; put '.stacks["ricarti-website-uploads-production"].StackId="arn:replaced"'; run rollback 'ROLLBACK\n'
t "rollback never deletes a stack it did not create" has "KEPT: production stack is not the one Gate B created"
t "  ... stack still there" eq "$(st '.stacks | has("ricarti-website-uploads-production")')" true
fresh; apply_ok; put '.drift="DRIFTED"'; run rollback 'ROLLBACK\n'
t "drifted stacks are kept for review" has "KEPT: production stack has drifted"
fresh; run rollback 'ROLLBACK\n'; t "rollback with no Gate B changes: refused" has "No recorded Gate B changes"

echo "== whole cycle: apply -> verify -> scan-test -> rollback -> apply again"
fresh; apply_ok; run verify; A=$RC; run scan-test 'TEST\n'; B=$RC; run rollback 'ROLLBACK\n'; C=$RC
t "apply, verify, scan-test, full rollback all succeed" eq "$A$B$C" 000
S0=$(snap); apply_ok
t "re-apply after rollback stops on the retained table (never adopted or overwritten)" has "already exists outside Gate B"
t "  ... nothing changed" eq "$(snap)" "$S0"

echo; echo "Gate B offline tests: $PASS passed, $FAIL failed"
[[ $FAIL == 0 ]]
