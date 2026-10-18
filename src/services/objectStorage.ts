// Minimal S3-compatible client for MinIO: AWS Signature V4 signing, bucket creation, object upload and streamed download
import { createHash, createHmac } from "crypto";
import { env } from "../config/env";

const region = "us-east-1";

export interface SignInput {
  method: string;
  host: string;
  path: string;
  headers: Record<string, string>;
  payloadHash: string;
  accessKey: string;
  secretKey: string;
  amzDate: string;
}

const sha256 = (value: Buffer | string) => createHash("sha256").update(value).digest("hex");
const hmac = (key: Buffer | string, value: string) => createHmac("sha256", key).update(value, "utf8").digest();

export function signV4(input: SignInput): string {
  const date = input.amzDate.slice(0, 8);
  const headers = { ...input.headers, host: input.host, "x-amz-content-sha256": input.payloadHash, "x-amz-date": input.amzDate };
  const names = Object.keys(headers).map((name) => name.toLowerCase()).sort();
  const lower = Object.fromEntries(Object.entries(headers).map(([name, value]) => [name.toLowerCase(), value.trim()]));
  const canonical = [input.method, input.path, "", ...names.map((name) => `${name}:${lower[name]}`), "", names.join(";"), input.payloadHash].join("\n");
  const scope = `${date}/${region}/s3/aws4_request`;
  const toSign = ["AWS4-HMAC-SHA256", input.amzDate, scope, sha256(canonical)].join("\n");
  const key = hmac(hmac(hmac(hmac(`AWS4${input.secretKey}`, date), region), "s3"), "aws4_request");
  const signature = createHmac("sha256", key).update(toSign, "utf8").digest("hex");
  return `AWS4-HMAC-SHA256 Credential=${input.accessKey}/${scope}, SignedHeaders=${names.join(";")}, Signature=${signature}`;
}

export function storageConfigured(): boolean {
  return Boolean(env.storageUrl && env.storageAccessKey && env.storageSecretKey);
}

async function storageRequest(method: string, path: string, body?: Buffer, contentType?: string): Promise<Response> {
  const url = new URL(path, env.storageUrl);
  const payloadHash = sha256(body ?? "");
  const amzDate = new Date().toISOString().replace(/[-:]/g, "").replace(/\.\d{3}/, "");
  const headers: Record<string, string> = contentType ? { "content-type": contentType } : {};
  const authorization = signV4({ method, host: url.host, path: url.pathname, headers, payloadHash, accessKey: env.storageAccessKey, secretKey: env.storageSecretKey, amzDate });
  return fetch(url, {
    method,
    headers: { ...headers, "x-amz-content-sha256": payloadHash, "x-amz-date": amzDate, authorization },
    body: body ? new Uint8Array(body) : undefined,
    signal: AbortSignal.timeout(30_000),
  });
}

export async function putObject(bucket: string, key: string, body: Buffer, contentType: string): Promise<void> {
  const bucketResponse = await storageRequest("PUT", `/${bucket}`);
  if (!bucketResponse.ok && bucketResponse.status !== 409) throw new Error(`bucket ${bucket} not available (${bucketResponse.status})`);
  const response = await storageRequest("PUT", `/${bucket}/${key}`, body, contentType);
  if (!response.ok) throw new Error(`upload of ${key} failed (${response.status})`);
}

export async function getObject(bucket: string, key: string): Promise<Response> {
  return storageRequest("GET", `/${bucket}/${key}`);
}
