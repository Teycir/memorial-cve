import { OAuthUtils } from '@mtsrc/mcp-runtime-oauth-utils';
import {
  assertUrlAllowedByEgressPolicy,
  createEgressContext
} from '@mtsrc/mcp-runtime-network';

// Policy explicitly allows ONLY the initial OAuth endpoint at 198.51.100.10:80.
const allowedPolicy = {
  entries: [{ cidr: '198.51.100.10/32', portRange: { from: 80, to: 80 } }]
};

const egress = createEgressContext({
  tenant: { identifier: 'mtr-tenant', functionBayTenantId: null },
  serverInstanceConfiguration: { enclaveId: 'enc_mtr', egressPolicy: allowedPolicy }
});

const config = {
  token_endpoint_auth_methods_supported: ['client_secret_post']
} as any;

const initialEndpoint = 'http://198.51.100.10/redirect-token';
const redirectTarget = 'http://198.51.100.20/token';

let initialCheck: any;
try {
  await assertUrlAllowedByEgressPolicy({
    url: initialEndpoint,
    egressPolicy: allowedPolicy as any
  });
  initialCheck = 'ALLOWED';
} catch (e: any) {
  initialCheck = { name: e.name, code: e?.data?.code, message: e?.data?.message ?? e.message };
}
console.log('INITIAL_POLICY_CHECK', JSON.stringify(initialCheck));

let redirectCheck: any;
try {
  await assertUrlAllowedByEgressPolicy({
    url: redirectTarget,
    egressPolicy: allowedPolicy as any
  });
  redirectCheck = 'NOT_BLOCKED';
} catch (e: any) {
  redirectCheck = {
    name: e.name,
    code: e?.data?.code,
    message: e?.data?.message ?? e.message
  };
}
console.log('REDIRECT_TARGET_POLICY_CHECK', JSON.stringify(redirectCheck));

let result: any;
try {
  result = await OAuthUtils.exchangeCodeForTokens({
    tokenEndpoint: initialEndpoint,
    clientId: 'mtr-client-003',
    clientSecret: 'MTR_SECRET_003_DO_NOT_USE',
    code: 'MTR_CODE_003_DO_NOT_USE',
    redirectUri: 'http://localhost/callback',
    config,
    tokenEndpointAuthMethod: 'client_secret_post',
    egress
  });
} catch (e: any) {
  result = {
    threw: true,
    name: e.name,
    code: e?.data?.code,
    message: e?.data?.message ?? e.message
  };
}
console.log('EXCHANGE_REDIRECT_RESULT', JSON.stringify(result));
