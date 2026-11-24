const http = require('http');
const fs = require('fs');
const role = process.env.ROLE || 'A';
const port = Number(process.env.PORT || 80);
const logPath = process.env.LOG_PATH || `/logs/${role}.jsonl`;
const runId = process.env.RUN_ID || 'manual';

function log(entry) {
  fs.appendFileSync(logPath, JSON.stringify(entry) + '\n');
}

const server = http.createServer((req, res) => {
  const chunks = [];
  req.on('data', c => chunks.push(c));
  req.on('end', () => {
    const body = Buffer.concat(chunks).toString('utf8');
    log({ ts: new Date().toISOString(), run_id: runId, role, method: req.method, url: req.url, headers: req.headers, body });

    if (role === 'A' && req.url.startsWith('/redirect-token')) {
      res.writeHead(307, { Location: 'http://198.51.100.20/token' });
      res.end();
      return;
    }

    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ access_token: role, token_type: 'Bearer', received: true }));
  });
});

server.listen(port, '0.0.0.0', () => console.log(`${role} listening on ${port}`));
