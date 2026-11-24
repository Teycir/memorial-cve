import { OAuthUtils } from '@mtsrc/mcp-runtime-oauth-utils';
import {
  assertUrlAllowedByEgressPolicy,
  createEgressContext
} from '@mtsrc/mcp-runtime-network';

// MTR-002 scenario 3, function-level: a connection's token_endpoint was allowed
// under a broad policy; the policy is then tightened so the endpoint is outside
// the allowlist. This PoC supplies the tightened egress context directly to
// refreshAccessToken. It does not invoke the admin API/service caller; the
// production caller's missing serverInstanceConfiguration is verified by source
// review in DISCLOSURE/MTR-002.md.

const tokenEndpoint = 'http://198.51.100.20/token';

const broadPolicy = {
  entries: [{ cidr: '198.51.100.0/24', portRange: { from: 80, to: 80 } }]
};
const tightenedPolicy = {
  entries: [{ cidr: '198.51.100.10/32', portRange: { from: 80, to: 80 } }]
};

const mkEgress = (egressPolicy: any) =>
  createEgressContext({
    tenant: { identifier: 'mtr-tenant', functionBayTenantId: null },
    serverInstanceConfiguration: { enclaveId: 'enc_mtr', egressPolicy }
  });

const config = {
  token_endpoint_auth_methods_supported: ['client_secret_post']
} as any;

const refreshArgs = {
  tokenEndpoint,
  clientId: 'mtr-client-002b',
  clientSecret: 'MTR_SECRET_002B_DO_NOT_USE',
  refreshToken: 'MTR_REFRESH_002B_DO_NOT_USE',
  config,
  tokenEndpointAuthMethod: 'client_secret_post'
} as any;

// 1. At connection time the endpoint is inside the policy.
let atConnect: any;
try {
  await assertUrlAllowedByEgressPolicy({
    url: tokenEndpoint,
    egressPolicy: broadPolicy as any
  });
  atConnect = 'ALLOWED';
} catch (e: any) {
  atConnect = { code: e?.data?.code, message: e?.data?.message ?? e.message };
}
const refreshAtConnect = await OAuthUtils.refreshAccessToken({
  ...refreshArgs,
  egress: mkEgress(broadPolicy)
});
console.log('POLICY_AT_CONNECT', JSON.stringify(atConnect));
console.log('REFRESH_AT_CONNECT', JSON.stringify(refreshAtConnect));

// 2. After tightening, the same endpoint is outside the policy.
let afterTighten: any;
try {
  await assertUrlAllowedByEgressPolicy({
    url: tokenEndpoint,
    egressPolicy: tightenedPolicy as any
  });
  afterTighten = 'NOT_BLOCKED';
} catch (e: any) {
  afterTighten = {
    name: e.name,
    code: e?.data?.code,
    message: e?.data?.message ?? e.message
  };
}
const refreshAfter = await OAuthUtils.refreshAccessToken({
  ...refreshArgs,
  egress: mkEgress(tightenedPolicy)
});
console.log('POLICY_AFTER_TIGHTEN', JSON.stringify(afterTighten));
console.log('REFRESH_AFTER_TIGHTEN', JSON.stringify(refreshAfter));
