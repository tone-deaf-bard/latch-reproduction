# Latch Reproduction

Reproduction of **"Wolf at the Door: Preventing Install-Time Attacks in npm with Latch"** (ASIA CCS '22).

---

## Setup

```bash
# Node.js 14 required (via nvm)
nvm install 14 && nvm use 14

cd latch/
mkdir -p straces manifests instances stats && touch vectors

cd parser/b3 && npm install && cd ../..
cd policy && npm init -y && npm install glob@7 pegjs && cd ..
cd analyzer && npm init -y && npm install glob@7 n-readlines@1 && cd ..
```

---

## Workflow (sqlite3 example)

**Step 1 — Install package and capture strace logs**
```bash
node cli/bin/npm-cli.js install sqlite3 --prefix /tmp/test_sqlite3
ls straces/sqlite3@6.0.1/   # verify strace files generated
```

**Step 2 — Generate manifest**
```bash
./generate_manifest.sh sqlite3@6.0.1
# Output: OK - Manifest generated: [ 'sqlite3@6.0.1_install' ]
```

**Step 3 — Check policy**
```bash
./check_policy.sh sqlite3@6.0.1
```

Expected result:
```
--- Developer policy ---
  ERROR - Rule Failed: <allMetadataMods> == {}
  ERROR - Rule Failed: <allFilesCreated> == {}
Result: BLOCKED

--- Maintainer policy ---
Result: PASSED
```

sqlite3 is blocked by the developer policy because its install script
compiles native C++ bindings, creating files and modifying metadata.
The maintainer policy passes it since no malicious behavior is detected.

---


## Reference

> Wyss et al. *Wolf at the Door: Preventing Install-Time Attacks in npm with Latch.* ASIA CCS '22.
> Artifacts: https://osf.io/pa8c2/?view_only=6083cfbdf7314b958172178ac05996b5
