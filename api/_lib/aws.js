// AWS clients for Vercel Functions. Credentials are short-lived: Vercel's OIDC token is exchanged for a role session
// (AssumeRoleWithWebIdentity) on each cold start and refreshed automatically. No access keys exist anywhere.
import { config } from '../uploads/_rules.js';

let cached = null;

export async function clients() {
  if (cached) return cached;
  const c = config();
  const [{ awsCredentialsProvider }, { S3Client }, { DynamoDBClient }, { DynamoDBDocumentClient }] = await Promise.all([
    import('@vercel/functions/oidc'), import('@aws-sdk/client-s3'), import('@aws-sdk/client-dynamodb'), import('@aws-sdk/lib-dynamodb'),
  ]);
  const credentials = awsCredentialsProvider({ roleArn: c.roleArn });
  const s3 = new S3Client({ region: c.region, credentials });
  const ddb = DynamoDBDocumentClient.from(new DynamoDBClient({ region: c.region, credentials }), {
    marshallOptions: { removeUndefinedValues: true },
  });
  cached = { s3, ddb, bucket: c.bucket, table: c.table };
  return cached;
}

export const _reset = () => { cached = null; };
