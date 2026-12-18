#!/usr/bin/env python3
# Stateful fake AWS CLI for the offline regression tests of ricarti-gate-a.sh (state in $MOCKSTATE).
# Synthetic data only. Test hooks: MOCK_DENY=<op>  -> AccessDenied for that operation
#                                  MOCK_TAMPER=<op>:<n>:<what> -> on the n-th call of <op>, simulate a console change
import sys, json, os
args=sys.argv[1:]
st_path=os.environ['MOCKSTATE']; S=json.load(open(st_path)) if os.path.exists(st_path) else {}
def save(): json.dump(S,open(st_path,'w'))
def opt(n, d=None):
    return args[args.index(n)+1] if n in args else d
def err(code, msg="mock"): sys.stderr.write(f"An error occurred ({code}) when calling the X operation: {msg}\n"); sys.exit(254)
def out(o): print(json.dumps(o)); sys.exit(0)
svc, op = args[0], args[1]
b = opt('--bucket'); bk = S.setdefault('buckets', {})
if os.environ.get('MOCK_DENY') == op: err('AccessDenied', 'User is not authorized')
if os.environ.get('MOCK_STACK_ERR') and op == 'describe-stacks': err('ValidationError', '1 validation error detected: bad input')
cnt = S.setdefault('calls', {}); cnt[op] = cnt.get(op, 0) + 1; save()
tp = os.environ.get('MOCK_TAMPER', '').split(':')
if len(tp) == 3 and tp[0] == op and cnt[op] == int(tp[1]):
    B0 = bk['ricarti-private-documents-137806983223-ca-central-1-an']
    if tp[2] == 'cors': B0.setdefault('cors', []).append({"ID":"console-rule","AllowedMethods":["GET"],"AllowedOrigins":["https://example.com"]})
    if tp[2] == 'policy':
        B0.setdefault('pol', {"Version":"2012-10-17","Statement":[]})['Statement'].append({"Sid":"ConsoleAdded","Effect":"Deny","Principal":"*","Action":"s3:DeleteBucket","Resource":"arn:aws:s3:::x"})
    save()
if svc=='sts': out({"Account":"137806983223","Arn":"arn:aws:sts::137806983223:assumed-role/AWSReservedSSO_AdministratorAccess_x/cris"})
if svc=='s3control':
    if op=='list-access-points': out({"AccessPointList":[]})
    if op=='get-public-access-block': out({"PublicAccessBlockConfiguration":{"BlockPublicAcls":True,"IgnorePublicAcls":True,"BlockPublicPolicy":True,"RestrictPublicBuckets":True}})
if svc=='s3api':
    if op=='get-bucket-replication': err('ReplicationConfigurationNotFoundError')
    if op=='get-object-lock-configuration': err('ObjectLockConfigurationNotFoundError')
    if op=='list-bucket-inventory-configurations': out({})
    O = S.setdefault('objects', {})
    if op=='list-object-versions':
        pre = opt('--prefix', '')
        v = [{'Key':k,'VersionId':'v1'} for k in O if k.startswith(pre)]
        if S.get('previewfiles') and 'preview/'.startswith(pre[:8]) and pre.startswith('preview/') and pre=='preview/': v.append({'Key':'preview/x','VersionId':'1'})
        out({'Versions':v} if v else {})
    if op=='put-object':
        if opt('--tagging'): err('AccessDenied','explicit deny in a resource-based policy')
        O[opt('--key')] = 'THREATS_FOUND' if 'eicar' in opt('--key') else 'NO_THREATS_FOUND'; save(); out({})
    if op=='get-object-tagging':
        k=opt('--key'); out({'TagSet':[{'Key':'GuardDutyMalwareScanStatus','Value':O[k]}]} if k in O else {'TagSet':[]})
    if op=='get-object':
        if O.get(opt('--key'))!='NO_THREATS_FOUND': err('AccessDenied','explicit deny')
        out({})
    if op in ('copy-object','create-multipart-upload','put-object-tagging','delete-object-tagging'): err('AccessDenied','explicit deny')
    if op=='delete-objects':
        d=json.loads(opt('--delete'))['Objects']
        for o in d: O.pop(o['Key'],None)
        save(); out({'Deleted':d})
    if op=='get-bucket-location':
        if b not in bk: err('NoSuchBucket')
        out({"LocationConstraint":"ca-central-1"})
    B = bk.get(b)
    if B is None and op!='create-bucket': err('NoSuchBucket')
    gets={'get-public-access-block':('pab','PublicAccessBlockConfiguration','NoSuchPublicAccessBlockConfiguration'),
          'get-bucket-ownership-controls':('own','OwnershipControls','OwnershipControlsNotFoundError'),
          'get-bucket-encryption':('enc','ServerSideEncryptionConfiguration','ServerSideEncryptionConfigurationNotFoundError'),
          'get-bucket-cors':('cors','CORSRules','NoSuchCORSConfiguration')}
    if op=='get-bucket-lifecycle-configuration':
        if 'lc' not in B: err('NoSuchLifecycleConfiguration')
        out({"TransitionDefaultMinimumObjectSize":"all_storage_classes_128K","Rules":B['lc']})
    if op in gets:
        k,f,e=gets[op]
        if k not in B: err(e)
        out({f:B[k]})
    if op=='get-bucket-policy':
        if 'pol' not in B: err('NoSuchBucketPolicy')
        out({"Policy":json.dumps(B['pol'])})
    if op=='get-bucket-versioning': out({"Status":B['ver']} if 'ver' in B else {})
    if op=='get-bucket-notification-configuration': out(B.get('notif',{}))
    puts={'put-public-access-block':('pab','--public-access-block-configuration',None),
          'put-bucket-ownership-controls':('own','--ownership-controls',None),
          'put-bucket-encryption':('enc','--server-side-encryption-configuration',None),
          'put-bucket-lifecycle-configuration':('lc','--lifecycle-configuration','Rules'),
          'put-bucket-cors':('cors','--cors-configuration','CORSRules'),
          'put-bucket-policy':('pol','--policy',None),
          'put-bucket-notification-configuration':('notif','--notification-configuration',None)}
    if op in puts:
        k,o,f=puts[op]; v=opt(o)
        try: v=json.loads(v)
        except Exception: v={"raw":v}
        if k=='pol' and os.environ.get('MOCK_NORMALIZE','1')=='1':
            def nj(x):
                if isinstance(x,list): return nj(x[0]) if len(x)==1 else [nj(i) for i in x]
                if isinstance(x,dict): return {kk:nj(vv) for kk,vv in x.items()}
                return x
            v=nj(v)   # like AWS: one-item lists come back as single values
        if k=='lc' and b=='ricarti-private-documents-137806983223-ca-central-1-an': S['lc_writes']=S.get('lc_writes',0)+1
        B[k]= v[f] if f else v; save(); out({})
    if op=='put-bucket-versioning': B['ver']=opt('--versioning-configuration').split('=')[1]; save(); out({})
    dels={'delete-public-access-block':'pab','delete-bucket-ownership-controls':'own','delete-bucket-encryption':'enc','delete-bucket-lifecycle':'lc','delete-bucket-cors':'cors','delete-bucket-policy':'pol'}
    if op in dels:
        if dels[op]=='lc' and b=='ricarti-private-documents-137806983223-ca-central-1-an': S['lc_writes']=S.get('lc_writes',0)+1
        B.pop(dels[op],None); save(); out({})
    if op=='create-bucket': bk[b]={}; save(); out({})
    if op=='put-bucket-tagging': out({})
if svc=='dynamodb':
    T=S.setdefault('table',{"Table":{"TableStatus":"ACTIVE","KeySchema":[{"AttributeName":"enquiryId","KeyType":"HASH"}],"AttributeDefinitions":[{"AttributeName":"enquiryId","AttributeType":"S"}],"DeletionProtectionEnabled":True}})
    if op=='describe-table': out(T)
    if op=='describe-time-to-live': out({"TimeToLiveDescription":S.get('ttl',{"TimeToLiveStatus":"DISABLED"})})
    if op=='update-time-to-live':
        spec=opt('--time-to-live-specification'); en='Enabled=true' in spec
        S['ttl']={"TimeToLiveStatus":"ENABLED","AttributeName":"expiresAt"} if en else {"TimeToLiveStatus":"DISABLED"}; save(); out({})
    if op=='update-table':
        u=json.loads(opt('--global-secondary-index-updates'))[0]
        if 'Create' in u:
            T['Table']['GlobalSecondaryIndexes']=[{"IndexName":"gsi1","KeySchema":u['Create']['KeySchema'],"Projection":u['Create']['Projection'],"IndexStatus":"ACTIVE"}]
            T['Table']['AttributeDefinitions']+= [{"AttributeName":"gsi1pk","AttributeType":"S"},{"AttributeName":"gsi1sk","AttributeType":"S"}]
        else: T['Table'].pop('GlobalSecondaryIndexes',None); T['Table']['AttributeDefinitions']=T['Table']['AttributeDefinitions'][:1]
        save(); out({})
    if op=='describe-continuous-backups': out({"ContinuousBackupsDescription":{"PointInTimeRecoveryDescription":{"PointInTimeRecoveryStatus":"ENABLED"}}})
if svc=='cloudformation':
    if op=='validate-template': out({})
    if op=='describe-stacks':
        if 'stack' not in S: err('ValidationError', 'Stack with id ricarti-website-uploads-preview does not exist')
        out({"Stacks":[{"StackId":"arn:stack/ricarti/1","StackStatus":S.get('stackstatus',"CREATE_COMPLETE"),"Outputs":[{"OutputKey":"UploadsRoleArn","OutputValue":"arn:aws:iam::137806983223:role/ricarti-website-uploads-preview"},{"OutputKey":"MalwareProtectionPlanId","OutputValue":"plan1"}]}]})
    if op=='deploy':
        S['stack']=True; S['roles']=['ricarti-website-uploads-preview','ricarti-guardduty-s3-malware-scan']; S['oidc']=True
        bk['ricarti-private-documents-137806983223-ca-central-1-an']['notif']={"EventBridgeConfiguration":{}}; save(); sys.exit(0)
    if op=='describe-stack-resources':
        if 'stack' not in S: err('ValidationError', 'Stack with id ricarti-website-uploads-preview does not exist')
        lid=opt('--logical-resource-id'); pid={'VercelOidcProvider':'arn:aws:iam::137806983223:oidc-provider/oidc.vercel.com/ricarti','MonthlyBudget':'ricarti-aws-monthly'}[lid]
        out({"StackResources":[{"PhysicalResourceId":pid}]})
    if op=='delete-stack': S.pop('stack',None); S['roles']=[]; S.pop('oidc',None); save(); out({})
    if op=='wait': sys.exit(0)
    if op=='describe-stack-events': out({"StackEvents":[]})
    if op=='detect-stack-drift': out({"StackDriftDetectionId":"d1"})
    if op=='describe-stack-drift-detection-status': out({"DetectionStatus":"DETECTION_COMPLETE","StackDriftStatus":S.get('drift','IN_SYNC')})
if svc=='iam':
    if op=='get-open-id-connect-provider':
        if not S.get('oidc'): err('NoSuchEntity')
        out({"Url":"oidc.vercel.com/ricarti","ClientIDList":["https://vercel.com/ricarti"]})
    if op=='get-role':
        rn=opt('--role-name')
        if rn.startswith('AWSReservedSSO'): out({"Role":{}})
        if rn not in S.get('roles',[]): err('NoSuchEntity')
        if 'scan' in rn: out({"Role":{"AssumeRolePolicyDocument":{"Statement":[{"Effect":"Allow","Principal":{"Service":"malware-protection-plan.guardduty.amazonaws.com"}}]}}})
        out({"Role":{"PermissionsBoundary":None,"AssumeRolePolicyDocument":{"Statement":[{"Effect":"Allow","Principal":{"Federated":"arn:aws:iam::137806983223:oidc-provider/oidc.vercel.com/ricarti"},"Condition":{"StringEquals":{"oidc.vercel.com/ricarti:aud":"https://vercel.com/ricarti","oidc.vercel.com/ricarti:sub":"owner:ricarti:project:ricarti-drywall-website:environment:preview"}}}]}}})
    if op=='get-role-policy':
        B='ricarti-private-documents-137806983223-ca-central-1-an'; R='arn:aws:dynamodb:ca-central-1:137806983223:table/ricarti-enquiries-preview'
        if 'uploads' in opt('--role-name'):
            out({"PolicyDocument":{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["s3:PutObject","s3:AbortMultipartUpload","s3:ListMultipartUploadParts","s3:DeleteObject","s3:GetObject","s3:GetObjectTagging"],"Resource":f"arn:aws:s3:::{B}/preview/*"},{"Effect":"Allow","Action":["dynamodb:GetItem","dynamodb:PutItem","dynamodb:UpdateItem","dynamodb:Query","dynamodb:BatchGetItem"],"Resource":[R,R+"/index/gsi1"]}]}})
        out({"PolicyDocument":{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["events:PutRule","events:DeleteRule","events:PutTargets","events:RemoveTargets"],"Resource":"arn:aws:events:ca-central-1:137806983223:rule/DO-NOT-DELETE-AmazonGuardDutyMalwareProtectionS3*"},{"Effect":"Allow","Action":["events:DescribeRule","events:ListTargetsByRule"],"Resource":"arn:aws:events:ca-central-1:137806983223:rule/DO-NOT-DELETE-AmazonGuardDutyMalwareProtectionS3*"},{"Effect":"Allow","Action":["s3:PutBucketNotification","s3:GetBucketNotification","s3:GetBucketLocation","s3:ListBucket"],"Resource":f"arn:aws:s3:::{B}"},{"Effect":"Allow","Action":["s3:GetObject","s3:GetObjectVersion","s3:GetObjectTagging","s3:GetObjectVersionTagging","s3:PutObjectTagging","s3:PutObjectVersionTagging"],"Resource":f"arn:aws:s3:::{B}/preview/*"}]}})
    if op=='list-attached-role-policies': out({"AttachedPolicies":[{"PolicyName":"ViewOnlyAccess"},{"PolicyName":"AWSMCPSignInOAuthAccessPolicy"}]} if opt('--role-name').startswith('AWSReserved') else {"AttachedPolicies":[]})
    if op=='list-role-policies' and opt('--role-name').startswith('AWSReserved'): out({"PolicyNames":["inline"]})
    if op=='list-role-policies': out({"PolicyNames":["uploads-least-privilege" if 'uploads' in opt('--role-name') else "scan-upload-folder"]})
    if op=='list-instance-profiles-for-role': out({"InstanceProfiles":[]})
    if op=='simulate-principal-policy':
        import fnmatch
        d1=json.load(open(os.path.join(os.path.dirname(os.path.realpath(__file__)),'..','claude-readonly-audit-inline.json')))
        vo={"Statement":[{"Effect":"Allow","Action":["s3:ListAllMyBuckets","s3:ListBucket","s3:ListMultiRegionAccessPoints","dynamodb:DescribeTable","dynamodb:DescribeTimeToLive","dynamodb:DescribeContinuousBackups","dynamodb:ListTables","dynamodb:ListBackups","iam:List*","iam:GetAccountSummary","lambda:List*","lambda:GetPolicy","cloudtrail:DescribeTrails","cloudtrail:LookupEvents","ec2:Describe*","sso:ListPermissionSets","logs:Describe*","kms:ListKeys","organizations:List*"],"Resource":"*"}]}
        act=opt('--action-names'); res=opt('--resource-arns')
        def L(x): return x if isinstance(x,list) else [x]
        allow=deny=False
        for d in (d1,vo):
            for st in d['Statement']:
                if not any(fnmatch.fnmatchcase(act.lower(),a.lower()) for a in L(st['Action'])): continue
                if not any(fnmatch.fnmatchcase(res,r) for r in L(st.get('Resource','*'))): continue
                if st['Effect']=='Deny': deny=True
                else: allow=True
        out({"EvaluationResults":[{"EvalDecision":"explicitDeny" if deny else ("allowed" if allow else "implicitDeny")}]})
    if op=='list-roles': out({"Roles":[{"RoleName":"AWSReservedSSO_ClaudeReadOnlyAudit_x","Arn":"arn:aws:iam::137806983223:role/aws-reserved/sso.amazonaws.com/ca-central-1/AWSReservedSSO_ClaudeReadOnlyAudit_x"}]})
    if op=='simulate-custom-policy':
        import fnmatch
        i=args.index('--policy-input-list'); docs=[]
        j=i+1
        while j<len(args) and not args[j].startswith('--'): docs.append(json.loads(args[j])); j+=1
        act=opt('--action-names'); res=opt('--resource-arns'); ctx={c['ContextKeyName']:c['ContextKeyValues'] for c in json.loads(opt('--context-entries'))}
        def L(x): return x if isinstance(x,list) else [x]
        def cond_ok(c):
            for op_,kv in (c or {}).items():
                for k,v in kv.items():
                    vals=ctx.get(k); want=L(v)
                    if op_=='StringNotEquals' or op_=='ArnNotEquals':
                        if vals is not None and any(x in want for x in vals): return False
                    elif op_=='StringEquals':
                        if vals is None or not any(x in want for x in vals): return False
                    elif op_=='ForAnyValue:StringEquals':
                        if vals is None or not any(x in want for x in vals): return False
                    elif op_=='Bool':
                        if vals is None or [str(x).lower() for x in vals]!=[str(x).lower() for x in want]: return False
                    elif op_=='StringLike':
                        if vals is None or not any(fnmatch.fnmatchcase(x,w) for x in vals for w in want): return False
            return True
        allow=deny=False
        for d in docs:
            for st in L(d.get('Statement',[])):
                if not any(fnmatch.fnmatchcase(act.lower(),a.lower()) for a in L(st['Action'])): continue
                if not any(fnmatch.fnmatchcase(res,r) for r in L(st.get('Resource','*'))): continue
                if not cond_ok(st.get('Condition')): continue
                if st['Effect']=='Deny': deny=True
                else: allow=True
        out({"EvaluationResults":[{"EvalDecision":"explicitDeny" if deny else ("allowed" if allow else "implicitDeny")}]})
if svc=='budgets':
    if op=='describe-budget':
        if not S.get('stack'): err('NotFoundException')
        out({"Budget":{}})
    if op=='describe-notifications-for-budget':
        if not S.get('stack'): err('NotFoundException')
        print('{"Notifications":[' + ','.join('{"NotificationType":"%s","ComparisonOperator":"GREATER_THAN","Threshold":%s,"ThresholdType":"ABSOLUTE_VALUE","NotificationState":"OK"}' % (t, v) for t, v in (("ACTUAL","5.0"),("ACTUAL","10.0"),("ACTUAL","20.0"),("FORECASTED","20.0"))) + ']}'); sys.exit(0)   # AWS returns decimals
if svc=='guardduty':
    if op=='list-malware-protection-plans': out({"MalwareProtectionPlans":[{"MalwareProtectionPlanId":"plan1"}] if S.get('stack') else []})
    if op=='get-malware-protection-plan': out({"Status":"ACTIVE","Role":"arn:aws:iam::137806983223:role/ricarti-guardduty-s3-malware-scan","ProtectedResource":{"S3Bucket":{"BucketName":"ricarti-private-documents-137806983223-ca-central-1-an","ObjectPrefixes":["preview/"]}},"Actions":{"Tagging":{"Status":"ENABLED"}}})
if svc=='cloudtrail':
    if op=='describe-trails': out({"trailList":[{"Name":"ricarti-management-trail","IsMultiRegionTrail":True}] if S.get('trail') else []})
    if op in('get-trail','get-trail-status'):
        if not S.get('trail'): err('TrailNotFoundException')
        out({"IsLogging":S.get('logging',False),"Trail":{"TrailARN":"arn:trail/ricarti","IsMultiRegionTrail":True}})
    if op=='create-trail': S['trail']=True; save(); out({})
    if op=='start-logging': S['logging']=True; save(); out({})
    if op=='delete-trail': S.pop('trail',None); S.pop('logging',None); save(); out({})
if svc=='accessanalyzer':
    if op=='list-analyzers': out({"analyzers":[{"status":"ACTIVE"}] if S.get('an') else []})
    if op=='get-analyzer':
        if not S.get('an'): err('ResourceNotFoundException')
        out({"analyzer":{"status":"ACTIVE","arn":"arn:analyzer/ricarti"}})
    if op=='create-analyzer': S['an']=True; save(); out({})
    if op=='delete-analyzer': S.pop('an',None); save(); out({})
sys.stderr.write("mock: unhandled "+" ".join(args)+"\n"); sys.exit(255)
