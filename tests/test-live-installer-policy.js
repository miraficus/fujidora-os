// Run: node tests/test-live-installer-policy.js
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = path.join(__dirname, '..', 'root');
const rulePath = path.join(root, 'usr/share/fujidora/10-fujidora-live-installer.rules');
assert.equal(fs.existsSync(path.join(root, 'etc/polkit-1/rules.d/10-fujidora-live-installer.rules')), false);
let rule;
vm.runInNewContext(fs.readFileSync(rulePath, 'utf8'), {
    polkit: { Result: { YES: 'yes' }, addRule: callback => { rule = callback; } }
});
const installer = { id: 'org.fedoraproject.pkexec.liveinst' };
for (const active of [true, false]) {
    assert.equal(rule(installer, { user: 'liveuser', local: true, active }), 'yes');
}
assert.equal(rule(installer, { user: 'liveuser', local: false }), undefined);
assert.equal(rule(installer, { user: 'mira', local: true }), undefined);
assert.equal(rule({ id: 'org.freedesktop.policykit.exec' }, { user: 'liveuser', local: true }), undefined);
console.log('Installer policy scope checks passed');
