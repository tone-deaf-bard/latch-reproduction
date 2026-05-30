#!/bin/bash
# generate_manifest.sh - Run strace analysis and generate a behavior manifest
# Usage: ./generate_manifest.sh <package@version>
# Example: ./generate_manifest.sh safe-pkg@1.0.0

PKG=$1
if [ -z "$PKG" ]; then
    echo "Usage: ./generate_manifest.sh <package@version>"
    echo "Example: ./generate_manifest.sh safe-pkg@1.0.0"
    exit 1
fi

echo "=== Generating manifest: $PKG ==="

# Check if strace files exist for the package
if [ ! -d "straces/$PKG" ]; then
    echo "ERROR: No strace files found for $PKG"
    echo "Run: node cli/bin/npm-cli.js install <tarball> --prefix /tmp/test"
    exit 1
fi

# Run analyzer to parse strace logs and produce manifest JSON
node -e "
const Analyzer = require('./analyzer/analyzer.js');
const analyzer = Analyzer();
analyzer.Analyze('$PKG');

const fs = require('fs');
const files = fs.readdirSync('./manifests').filter(f => f.startsWith('$PKG'));

if (files.length > 0) {
    console.log('OK - Manifest generated:', files);
} else {
    console.log('ERROR - Generation failed. Check analyzer/errors.txt:');
    console.log(fs.readFileSync('./analyzer/errors.txt', 'utf8'));
}
"
