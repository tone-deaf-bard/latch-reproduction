#!/bin/bash
# check_policy.sh - Check a package manifest against developer and maintainer policies
# Shows manifest summary and which specific rules triggered BLOCKED
# Usage: ./check_policy.sh <package@version>

PKG=$1
if [ -z "$PKG" ]; then
    echo "Usage: ./check_policy.sh <package@version>"
    exit 1
fi

echo "=== Policy check: $PKG ==="

node << EOF
const { EnforcePolicy } = require('./policy/policyParser.js');
const fs = require('fs');
const path = require('path');
const pkg = '$PKG';

// ── Verify manifest exists ────────────────────────────────────────────────
const manifestDir = './manifests';
const manifestFiles = fs.readdirSync(manifestDir).filter(f => f.startsWith(pkg));
if (manifestFiles.length === 0) {
    console.log('ERROR: No manifest found. Run generate_manifest.sh first.');
    process.exit(1);
}

// ── Load and summarize manifest ───────────────────────────────────────────
console.log('Manifests found:', manifestFiles);
console.log('');
console.log('=== Manifest Summary ===');

manifestFiles.forEach(file => {
    const script = file.replace(pkg + '_', '');
    const manifest = JSON.parse(fs.readFileSync(path.join(manifestDir, file)));

    console.log('[' + script + ']');
    console.log('  successful     :', manifest.successful);
    console.log('  timedOut       :', manifest.timedOut);

    // Network behavior
    const pub = manifest.publicHosts || [];
    const loc = manifest.localHosts  || [];
    const prv = manifest.privateHosts|| [];
    if (pub.length) console.log('  publicHosts    :', JSON.stringify(pub));
    if (loc.length) console.log('  localHosts     :', JSON.stringify(loc));
    if (prv.length) console.log('  privateHosts   :', JSON.stringify(prv));

    // File behavior
    if ((manifest.create||[]).length)
        console.log('  filesCreated   :', manifest.create);
    if ((manifest.write||[]).length)
        console.log('  filesWritten   :', manifest.write);
    if ((manifest.delete||[]).length)
        console.log('  filesDeleted   :', manifest.delete);
    if ((manifest.rename||[]).length)
        console.log('  filesRenamed   :', manifest.rename);
    if ((manifest.metadataMods||[]).length)
        console.log('  metadataMods   :', manifest.metadataMods);

    // Exec behavior
    const execs = [...(manifest.elevatedExecs||[]), ...(manifest.lowerExecs||[])];
    if (execs.length) {
        console.log('  execCommands   :', execs.map(e => e.cmd));
        const netExec = execs.filter(e =>
            e.fds && (
                (e.fds.stdout && e.fds.stdout.type === 'socket') ||
                (e.fds.stdin  && e.fds.stdin.type  === 'socket')
            )
        );
        if (netExec.length)
            console.log('  execOverNetwork:', netExec.map(e => e.cmd));
    }
    console.log('');
});

// ── Helper: run policy and show which rules failed ────────────────────────
function checkWithDetails(pkg, policyFile, policyName) {
    const peg    = require('./policy/node_modules/pegjs');
    const grammar = fs.readFileSync('./policy/policy.pegjs').toString();
    const parser  = peg.generate(grammar);

    const policy = JSON.parse(fs.readFileSync(policyFile).toString());

    // Re-implement GetPkgManifests inline to get symbols
    const scripts = ['preinstall','install','postinstall',
                     'preuninstall','uninstall','postuninstall'];

    function GetBlankManifest() {
        return {
            successful:true, timedOut:false,
            ruidRoot:false, euidRoot:false, rgidRoot:false, egidRoot:false,
            metadataRequests:new Set(), metadataMods:new Set(),
            openRead:new Set(), openWrite:new Set(),
            filesRead:new Set(), filesWritten:new Set(),
            filesRenamed:new Set(), filesDeleted:new Set(),
            filesCreated:new Set(),
            localHosts:new Set(), localNetworkHosts:new Set(), remoteHosts:new Set(),
            priveledgedCommands:new Set(), unpriveledgedCommands:new Set(),
            priveledgedExecFiles:new Set(), unpriveledgedExecFiles:new Set(),
            priveledgedExecOutputOverNetwork:false,
            unpriveledgedExecOutputOverNetwork:false,
        };
    }

    // Load symbols the same way policyParser does
    const { EnforcePolicy: EP } = require('./policy/policyParser.js');

    // Patch parser to track which rules fail
    const failedRules = [];
    const originalParse = parser.parse.bind(parser);

    // Use EnforcePolicy but intercept rule results
    const policyObj = JSON.parse(fs.readFileSync(policyFile).toString());
    parser.symbols = (() => {
        // borrow GetPkgManifests from policyParser via module internals
        const pm = require('./policy/policyParser.js');
        // call internal via a trick: EnforcePolicy sets parser.symbols
        // so we run it once silently to populate
        return null;
    })();

    console.log('=== ' + policyName + ' ===');

    // Run EnforcePolicy with console.log capturing
    const oldLog = console.log;
    const logLines = [];
    console.log = (...args) => logLines.push(args.join(' '));
    const result = EP(pkg, policyFile);
    console.log = oldLog;

    // Print only the ERROR lines (rules that failed)
    const errorLines = logLines.filter(l => l.startsWith('ERROR') || l.startsWith('WARN'));
    if (errorLines.length === 0) {
        console.log('  No rules violated.');
    } else {
        errorLines.forEach(l => console.log(' ', l));
    }
    console.log('Result:', result ? 'PASSED (install allowed)' : 'BLOCKED (policy violation)');
    console.log('');
    return result;
}

checkWithDetails(pkg, './policy/developer.json',  '--- Developer policy ---');
checkWithDetails(pkg, './policy/maintainer.json', '--- Maintainer policy ---');
