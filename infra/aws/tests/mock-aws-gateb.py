#!/usr/bin/env python3
# Stateful fake AWS CLI for the offline regression tests of ricarti-gate-b.sh (state in $MOCKSTATE). Synthetic data only.
# Models: the bucket (policy, CORS, lifecycle, versioned objects with scan tags), CloudFormation stacks whose resources follow
# their parameters (roles, malware plan prefixes, production table with Retain), DynamoDB items, IAM policy simulation.
# Test hooks: MOCK_DENY=<op>                      -> AccessDenied for that operation
#             MOCK_TAMPER=<op>:<n>:<what>         -> on the n-th call of <op>, simulate a console change (cors|policy)
#             MOCK_DEPLOY_FAIL=<stack>            -> that stack's deploy fails (create -> ROLLBACK_COMPLETE, update -> UPDATE_ROLLBACK_COMPLETE)
#             MOCK_WIDE_ROLE=1                    -> production upload role also allowed on preview/* (isolation must FAIL)
#             MOCK_NORMALIZE=0|1 (default 1)      -> AWS returns one-item lists in policies as scalars
import sys, json, os, fnmatch
args = sys.argv[1:]
st_path = os.environ['MOCKSTATE']; S = json.load(open(st_path))
def save(): json.dump(S, open(st_path, 'w'))
def opt(n, d=None): return args[args.index(n)+1] if n in args else d
def err(code, msg="mock"): sys.stderr.write(f"An error occurred ({code}) when calling the X operation: {msg}\n"); sys.exit(254)
def out(o): print(json.dumps(o)); sys.exit(0)
def L(x): return x if isinstance(x, list) else [x]
ACC = '137806983223'; BKT = 'ricarti-private-documents-137806983223-ca-central-1-an'; REG = 'ca-central-1'
PV, PR = 'ricarti-website-uploads-preview', 'ricarti-website-uploads-production'
SCAN = 'ricarti-guardduty-s3-malware-scan'
svc, op = args[0], args[1]
if os.environ.get('MOCK_DENY') == op: err('AccessDenied', 'User is not authorized')
cnt = S.setdefault('calls', {}); cnt[op] = cnt.get(op, 0) + 1; save()
B0 = S['buckets'][BKT]
tp = os.environ.get('MOCK_TAMPER', '').split(':')
if len(tp) == 3 and tp[0] == op and cnt[op] == int(tp[1]):
    if tp[2] == 'cors': B0.setdefault('cors', []).append({"ID": "console-rule", "AllowedMethods": ["GET"], "AllowedOrigins": ["https://example.com"]})
    if tp[2] == 'policy': B0['pol']['Statement'].append({"Sid": "ConsoleAdded", "Effect": "Deny", "Principal": "*", "Action": "s3:DeleteBucket", "Resource": "arn:aws:s3:::x"})
    save()
ST = S.setdefault('stacks', {})
def P(stack, k, d=None): return ST.get(stack, {}).get('Parameters', {}).get(k, d)
def live(stack): return stack in ST and ST[stack]['StackStatus'] not in ('ROLLBACK_COMPLETE',)

# ---- resources derived from stacks
def roles():
    r = {}
    for name in (PV, PR):
        if not live(name): continue
        env = P(name, 'VercelEnvironment'); r['ricarti-website-uploads-' + env] = ('upload', name)
        if P(name, 'CreateScanning', 'true') == 'true': r[SCAN] = ('scan', name)
    return r
def role_doc(rn):
    kind, stack = roles()[rn]
    pre = P(stack, 'KeyPrefix'); tbl = f"arn:aws:dynamodb:{REG}:{ACC}:table/{P(stack, 'TableName')}"
    if kind == 'upload':
        res = [f"arn:aws:s3:::{BKT}/{pre}/*"] + ([f"arn:aws:s3:::{BKT}/preview/*"] if os.environ.get('MOCK_WIDE_ROLE') and P(stack, 'VercelEnvironment') == 'production' else [])
        return {"Version": "2012-10-17", "Statement": [
            {"Effect": "Allow", "Action": ["s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts", "s3:DeleteObject", "s3:GetObject", "s3:GetObjectTagging"], "Resource": res},
            {"Effect": "Allow", "Action": ["dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:UpdateItem", "dynamodb:Query", "dynamodb:BatchGetItem"], "Resource": [tbl, tbl + "/index/gsi1"]}]}
    objs = [f"arn:aws:s3:::{BKT}/{pre}/*"] + ([f"arn:aws:s3:::{BKT}/pending/*"] if P(stack, 'ScanPending') == 'true' else [])
    return {"Version": "2012-10-17", "Statement": [
        {"Effect": "Allow", "Action": ["s3:PutBucketNotification", "s3:GetBucketNotification", "s3:GetBucketLocation", "s3:ListBucket"], "Resource": f"arn:aws:s3:::{BKT}"},
        {"Effect": "Allow", "Action": ["s3:GetObject", "s3:GetObjectVersion", "s3:GetObjectTagging", "s3:GetObjectVersionTagging", "s3:PutObjectTagging", "s3:PutObjectVersionTagging"], "Resource": objs}]}
def plan_prefixes():
    return ['preview/'] + (['pending/'] if P(PV, 'ScanPending') == 'true' else [])

# ---------------------------------------------------------------------------------------------------- sts / s3control
if svc == 'sts': out({"Account": ACC, "Arn": f"arn:aws:sts::{ACC}:assumed-role/AWSReservedSSO_AdministratorAccess_x/cris"})
if svc == 's3control' and op == 'list-access-points': out({"AccessPointList": []})
# ---------------------------------------------------------------------------------------------------------------- s3
O = S.setdefault('objects', {})   # key -> {"tag": str|None, "versions": [ids], "markers": [ids], "size": int, "at": iso}
if svc == 's3api':
    if op == 'get-bucket-replication': err('ReplicationConfigurationNotFoundError')
    if op == 'get-object-lock-configuration': err('ObjectLockConfigurationNotFoundError')
    if op == 'get-bucket-location': out({"LocationConstraint": REG})
    if op == 'list-objects-v2':
        pre = opt('--prefix', ''); pf = sorted({pre + k[len(pre):].split('/')[0] + '/' for k in O if k.startswith(pre) and '/' in k[len(pre):]})
        out({"CommonPrefixes": [{"Prefix": p} for p in pf]} if pf else {})
    if op == 'list-object-versions':
        pre = opt('--prefix', ''); V = []; M = []
        for k, o in O.items():
            if not k.startswith(pre): continue
            for i, v in enumerate(o['versions']): V.append({"Key": k, "VersionId": v, "IsLatest": i == len(o['versions']) - 1 and not o['markers'], "Size": o.get('size', 10), "LastModified": o.get('at', '2026-12-18T10:00:00Z')})
            for m in o['markers']: M.append({"Key": k, "VersionId": m, "IsLatest": True})
        r = {}
        if V: r['Versions'] = V
        if M: r['DeleteMarkers'] = M
        out(r)
    if op == 'put-object':
        if opt('--tagging'): err('AccessDenied', 'explicit deny in a resource-based policy')
        k = opt('--key'); pre = k.split('/')[0] + '/'
        tag = ('THREATS_FOUND' if 'eicar' in k else 'NO_THREATS_FOUND') if pre in plan_prefixes() else None
        o = O.setdefault(k, {"versions": [], "markers": []}); o['versions'].append('v%d' % (len(o['versions']) + 1)); o['tag'] = tag; save(); out({})
    if op == 'get-object-tagging':
        o = O.get(opt('--key')); out({'TagSet': [{'Key': 'GuardDutyMalwareScanStatus', 'Value': o['tag']}]} if o and o.get('tag') else {'TagSet': []})
    if op == 'get-object':
        if (O.get(opt('--key')) or {}).get('tag') != 'NO_THREATS_FOUND': err('AccessDenied', 'explicit deny')
        out({})
    if op in ('copy-object', 'create-multipart-upload', 'put-object-tagging', 'delete-object-tagging'): err('AccessDenied', 'explicit deny')
    if op == 'delete-objects':
        d = json.loads(opt('--delete'))['Objects']
        for x in d:
            o = O.get(x['Key'])
            if not o: continue
            if x['VersionId'] in o['versions']: o['versions'].remove(x['VersionId'])
            if x['VersionId'] in o['markers']: o['markers'].remove(x['VersionId'])
            if not o['versions'] and not o['markers']: O.pop(x['Key'])
        save(); out({'Deleted': d})
    gets = {'get-public-access-block': ('pab', 'PublicAccessBlockConfiguration', 'NoSuchPublicAccessBlockConfiguration'),
            'get-bucket-ownership-controls': ('own', 'OwnershipControls', 'OwnershipControlsNotFoundError'),
            'get-bucket-encryption': ('enc', 'ServerSideEncryptionConfiguration', 'ServerSideEncryptionConfigurationNotFoundError'),
            'get-bucket-cors': ('cors', 'CORSRules', 'NoSuchCORSConfiguration')}
    if op == 'get-bucket-lifecycle-configuration':
        if 'lc' not in B0: err('NoSuchLifecycleConfiguration')
        out({"TransitionDefaultMinimumObjectSize": "all_storage_classes_128K", "Rules": B0['lc']})
    if op in gets:
        k, f, e = gets[op]
        if k not in B0: err(e)
        out({f: B0[k]})
    if op == 'get-bucket-policy':
        if 'pol' not in B0: err('NoSuchBucketPolicy')
        out({"Policy": json.dumps(B0['pol'])})
    if op == 'get-bucket-versioning': out({"Status": B0['ver']})
    if op in ('put-bucket-policy', 'put-bucket-cors'):
        v = json.loads(opt('--policy') or opt('--cors-configuration'))
        if op == 'put-bucket-policy':
            if os.environ.get('MOCK_NORMALIZE', '1') == '1':
                def nj(x):
                    if isinstance(x, list): return nj(x[0]) if len(x) == 1 and not isinstance(x[0], dict) else [nj(i) for i in x]
                    if isinstance(x, dict): return {kk: nj(vv) for kk, vv in x.items()}
                    return x
                v = nj(v)
            B0['pol'] = v
        else: B0['cors'] = v['CORSRules']
        S['bucket_writes'] = S.get('bucket_writes', 0) + 1; save(); out({})
    if op.startswith('put-bucket-lifecycle') or op == 'delete-bucket-lifecycle': S['lc_writes'] = S.get('lc_writes', 0) + 1; save(); out({})
# ---------------------------------------------------------------------------------------------------------- dynamodb
T = S.setdefault('tables', {})
I = S.setdefault('items', {})   # "table|enquiryId" -> {"status": ...}
if svc == 'dynamodb':
    tn = opt('--table-name')
    if tn not in T: err('ResourceNotFoundException', 'Requested resource not found')
    t = T[tn]
    if op == 'describe-table':
        out({"Table": {"TableName": tn, "TableStatus": "ACTIVE", "KeySchema": [{"AttributeName": "enquiryId", "KeyType": "HASH"}],
                       "BillingModeSummary": {"BillingMode": "PAY_PER_REQUEST"}, "DeletionProtectionEnabled": t.get('dp', True),
                       "GlobalSecondaryIndexes": [{"IndexName": "gsi1", "KeySchema": [{"AttributeName": "gsi1pk", "KeyType": "HASH"}, {"AttributeName": "gsi1sk", "KeyType": "RANGE"}], "Projection": {"ProjectionType": "ALL"}, "IndexStatus": "ACTIVE"}]}})
    if op == 'describe-time-to-live': out({"TimeToLiveDescription": {"TimeToLiveStatus": t.get('ttl', 'DISABLED')}})
    if op == 'describe-continuous-backups': out({"ContinuousBackupsDescription": {"PointInTimeRecoveryDescription": {"PointInTimeRecoveryStatus": "ENABLED"}}})
    k = tn + '|' + json.loads(opt('--key'))['enquiryId']['S'] if opt('--key') else None
    if op == 'get-item':
        it = I.get(k); out({"Item": {"status": {"S": it['status']}}} if it else {})
    if op == 'delete-item':
        it = I.pop(k, None); S['ddb_deletes'] = S.get('ddb_deletes', 0) + (1 if it else 0); save()
        out({"Attributes": {"enquiryId": {"S": k}}} if it else {})
# ---------------------------------------------------------------------------------------------------- cloudformation
if svc == 'cloudformation':
    sn = opt('--stack-name')
    if op == 'validate-template': out({})
    if op == 'describe-stacks':
        if sn not in ST: err('ValidationError', f'Stack with id {sn} does not exist')
        s = ST[sn]; outs = [{"OutputKey": "UploadsRoleArn", "OutputValue": f"arn:aws:iam::{ACC}:role/ricarti-website-uploads-{s['Parameters']['VercelEnvironment']}"}]
        if s['Parameters'].get('CreateScanning', 'true') == 'true': outs.append({"OutputKey": "MalwareProtectionPlanId", "OutputValue": "plan1"})
        out({"Stacks": [{"StackId": s['StackId'], "StackStatus": s['StackStatus'], "Outputs": outs,
                         "Parameters": [{"ParameterKey": k, "ParameterValue": v} for k, v in s['Parameters'].items()]}]})
    if op == 'deploy':
        i = args.index('--parameter-overrides') + 1; ov = {}
        while i < len(args) and not args[i].startswith('--'): k, v = args[i].split('=', 1); ov[k] = v; i += 1
        tags = []; i = args.index('--tags') + 1
        while i < len(args) and not args[i].startswith('--'): tags.append(args[i]); i += 1
        S.setdefault('deploys', []).append({"stack": sn, "params": ov, "tags": tags})
        fail = os.environ.get('MOCK_DEPLOY_FAIL') == sn
        if sn in ST:
            if fail: ST[sn]['StackStatus'] = 'UPDATE_ROLLBACK_COMPLETE'; save(); sys.stderr.write('Failed to create/update the stack\n'); sys.exit(255)
            ST[sn]['Parameters'].update(ov); ST[sn]['StackStatus'] = 'UPDATE_COMPLETE'
        else:
            ST[sn] = {"StackId": f"arn:aws:cloudformation:{REG}:{ACC}:stack/{sn}/new-{len(S['deploys'])}", "StackStatus": 'ROLLBACK_COMPLETE' if fail else 'CREATE_COMPLETE', "Parameters": ov}
            if fail: save(); sys.stderr.write('Failed to create/update the stack\n'); sys.exit(255)
        if ov.get('CreateTable') == 'true': T[ov['TableName']] = {"owner": sn}
        save(); sys.exit(0)
    if op == 'describe-stack-resources':
        if sn not in ST: err('ValidationError', f'Stack with id {sn} does not exist')
        lid = opt('--logical-resource-id'); pid = {'EnquiryTable': P(sn, 'TableName') if P(sn, 'CreateTable') == 'true' else None}.get(lid)
        out({"StackResources": [{"PhysicalResourceId": pid}] if pid else []})
    if op == 'delete-stack': ST.pop(sn, None); save(); out({})      # EnquiryTable has DeletionPolicy Retain: table stays
    if op == 'describe-stack-events': out({"StackEvents": [{"LogicalResourceId": "WebsiteUploadsRole", "ResourceStatus": "CREATE_FAILED", "ResourceStatusReason": "mock failure"}]})
    if op == 'detect-stack-drift': out({"StackDriftDetectionId": "d1"})
    if op == 'describe-stack-drift-detection-status': out({"DetectionStatus": "DETECTION_COMPLETE", "StackDriftStatus": S.get('drift', 'IN_SYNC')})
# --------------------------------------------------------------------------------------------------------------- iam
if svc == 'iam':
    R = roles()
    if op == 'get-open-id-connect-provider':
        if not S.get('oidc'): err('NoSuchEntity')
        out({"Url": "oidc.vercel.com/ricarti", "ClientIDList": ["https://vercel.com/ricarti"]})
    rn = opt('--role-name')
    if op in ('get-role', 'list-role-policies', 'get-role-policy', 'list-attached-role-policies', 'list-instance-profiles-for-role') and rn not in R: err('NoSuchEntity', 'role not found')
    if op == 'get-role':
        if R[rn][0] == 'scan': out({"Role": {"AssumeRolePolicyDocument": {"Statement": [{"Effect": "Allow", "Principal": {"Service": "malware-protection-plan.guardduty.amazonaws.com"}}]}}})
        env = P(R[rn][1], 'VercelEnvironment')
        out({"Role": {"AssumeRolePolicyDocument": {"Statement": [{"Effect": "Allow", "Principal": {"Federated": f"arn:aws:iam::{ACC}:oidc-provider/oidc.vercel.com/ricarti"},
             "Condition": {"StringEquals": {"oidc.vercel.com/ricarti:aud": "https://vercel.com/ricarti", "oidc.vercel.com/ricarti:sub": f"owner:ricarti:project:ricarti-drywall-website:environment:{env}"}}}]}}})
    if op == 'list-role-policies': out({"PolicyNames": ["scan-upload-folder" if R[rn][0] == 'scan' else "uploads-least-privilege"]})
    if op == 'get-role-policy': out({"PolicyDocument": role_doc(rn)})
    if op == 'list-attached-role-policies': out({"AttachedPolicies": []})
    if op == 'list-instance-profiles-for-role': out({"InstanceProfiles": []})
    if op == 'simulate-custom-policy':
        i = args.index('--policy-input-list'); docs = []; j = i + 1
        while j < len(args) and not args[j].startswith('--'): docs.append(json.loads(args[j])); j += 1
        act = opt('--action-names'); res = opt('--resource-arns'); ctx = {c['ContextKeyName']: c['ContextKeyValues'] for c in json.loads(opt('--context-entries'))}
        def cond_ok(c):
            for op_, kv in (c or {}).items():
                for k, v in kv.items():
                    vals = ctx.get(k); want = L(v)
                    if op_ in ('StringNotEquals', 'ArnNotEquals'):
                        if vals is not None and any(x in want for x in vals): return False
                    elif op_ in ('StringEquals', 'ForAnyValue:StringEquals'):
                        if vals is None or not any(x in want for x in vals): return False
                    elif op_ == 'Bool':
                        if vals is None or [str(x).lower() for x in vals] != [str(x).lower() for x in want]: return False
                    else: raise SystemExit('mock: unsupported condition ' + op_)
            return True
        allow = deny = False
        for d in docs:
            for st in L(d.get('Statement', [])):
                if not any(fnmatch.fnmatchcase(act.lower(), a.lower()) for a in L(st['Action'])): continue
                if not any(fnmatch.fnmatchcase(res, r) for r in L(st.get('Resource', '*'))): continue
                if not cond_ok(st.get('Condition')): continue
                if st['Effect'] == 'Deny': deny = True
                else: allow = True
        out({"EvaluationResults": [{"EvalDecision": "explicitDeny" if deny else ("allowed" if allow else "implicitDeny")}]})
# ------------------------------------------------------------------------------------------------ guardduty and others
if svc == 'guardduty':
    if op == 'list-malware-protection-plans': out({"MalwareProtectionPlans": [{"MalwareProtectionPlanId": "plan1"}] if live(PV) else []})
    if op == 'get-malware-protection-plan':
        if not live(PV): err('ResourceNotFoundException')
        out({"Status": "ACTIVE", "Role": f"arn:aws:iam::{ACC}:role/{SCAN}", "ProtectedResource": {"S3Bucket": {"BucketName": BKT, "ObjectPrefixes": S.get('plan_override') or plan_prefixes()}}, "Actions": {"Tagging": {"Status": "ENABLED"}}})
if svc == 'budgets' and op == 'describe-notifications-for-budget':
    print('{"Notifications":[' + ','.join('{"NotificationType":"%s","ComparisonOperator":"GREATER_THAN","Threshold":%s,"ThresholdType":"ABSOLUTE_VALUE"}' % (t, v) for t, v in (("ACTUAL", "5.0"), ("ACTUAL", "10.0"), ("ACTUAL", "20.0"), ("FORECASTED", "20.0"))) + ']}'); sys.exit(0)
if svc == 'cloudtrail' and op == 'get-trail-status': out({"IsLogging": True})
if svc == 'accessanalyzer' and op == 'list-analyzers': out({"analyzers": [{"status": "ACTIVE"}]})
sys.stderr.write("mock: unhandled " + " ".join(args) + "\n"); sys.exit(255)
