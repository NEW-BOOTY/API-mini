// Generic Node.js mimic for web & device
const axios = require('axios');
const net = require('net');

const [,, target, ...actions] = process.argv;
const actionSet = new Set(actions);

if (target.startsWith('http')) {
    (async () => {
        if (actionSet.has('fetch')) {
            const resp = await axios.get(target);
            console.log(resp.data.slice(0, 200));
        }
        if (actionSet.has('post')) {
            await axios.post(target, { key: 'mimic' });
        }
    })();
} else {
    const [host, port] = target.split(':');
    if (actionSet.has('test')) {
        const client = new net.Socket();
        client.connect(parseInt(port), host, () => {
            console.log('Port open');
            client.destroy();
        });
        client.on('error', () => console.log('Port closed'));
    }
}
