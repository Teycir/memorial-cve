import { lookup as nodeLookup } from 'node:dns/promises';

// The transport resolver (Bun.dns) is made to return the lab transport IP.
// The policy resolver (node:dns/promises) resolves the same hostname via the OS
// resolver to 127.0.0.1. This reproduces the split-brain DNS condition.
const transportAddress = '1.1.1.2';
const policyAddress = '127.0.0.1';
let policyMode = false;
const realBunLookup = Bun.dns.lookup.bind(Bun.dns);
(Bun.dns as any).lookup = async (hostname: string, opts?: any) => {
  if (hostname === 'localhost') {
    return [{ address: policyMode ? policyAddress : transportAddress, family: 4 }];
  }
  return realBunLookup(hostname, opts);
};

const { safeFetch, isPublicIp } = await import('@lowerdeck/ssrf');
const { assertUrlAllowedByEgressPolicy } = await import('@mtsrc/mcp-runtime-network');

const allowedPolicy = {
  entries: [{ cidr: '127.0.0.1/32', portRange: { from: 80, to: 80 } }]
};
const transportPolicy = {
  entries: [{ cidr: '1.1.1.2/32', portRange: { from: 80, to: 80 } }]
};

policyMode = true;
const nodeAddresses = await nodeLookup('localhost', { all: true });
policyMode = false;
console.log('NODE_POLICY_RESOLUTION', JSON.stringify(nodeAddresses));
console.log('TRANSPORT_IP', transportAddress, 'IS_PUBLIC', isPublicIp(transportAddress));

let transportCheck: any;
try {
  policyMode = false;
  await assertUrlAllowedByEgressPolicy({
    url: 'http://localhost/mtr001',
    egressPolicy: allowedPolicy as any
  });
  transportCheck = 'NOT_BLOCKED';
} catch (e: any) {
  transportCheck = {
    name: e.name,
    code: e?.data?.code,
    message: e?.data?.message ?? e.message
  };
} finally {
  policyMode = false;
}
console.log('POLICY_CHECK_TRANSPORT_IP', JSON.stringify(transportCheck));

let policyCheck: any;
try {
  policyMode = true;
  await assertUrlAllowedByEgressPolicy({
    url: 'http://localhost/mtr001',
    egressPolicy: allowedPolicy as any
  });
  policyCheck = 'ALLOWED';
} catch (e: any) {
  policyCheck = {
    name: e.name,
    code: e?.data?.code,
    message: e?.data?.message ?? e.message
  };
} finally {
  policyMode = false;
}
console.log('POLICY_CHECK_POLICY_IP', JSON.stringify(policyCheck));

const response = await safeFetch('http://localhost/mtr001', {
  assertUrl: async url => {
    policyMode = true;
    try {
      await assertUrlAllowedByEgressPolicy({
        url: url.toString(),
        egressPolicy: allowedPolicy as any
      });
    } finally {
      policyMode = false;
    }
  }
});
console.log('SAFEFETCH_STATUS', response.status);
console.log('SAFEFETCH_BODY', await response.text());
