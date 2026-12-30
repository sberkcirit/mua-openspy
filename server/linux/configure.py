# Builds one compose project from the two OpenSpy repositories, with only the services MUA needs published.
from pathlib import Path
import shutil, sys
import yaml

core, web, out = map(Path, sys.argv[1:4])
out.mkdir(parents=True, exist_ok=True)
services = yaml.safe_load((web/'docker-compose.yaml').read_text())['services']
games = yaml.safe_load((core/'docker-compose.yaml').read_text())['services']
env = dict(l.split('=', 1) for l in (core/'.env-local').read_text().splitlines() if '=' in l and not l.startswith('#'))
seed = services['seeder']['environment']
env['OPENSPY_API_KEY'] = seed['HTTP_API_KEY']
env['OPENSPY_AMQP_USER'] = seed['RABBITMQ_DEFAULT_USER']
env['OPENSPY_AMQP_PASSWORD'] = seed['RABBITMQ_DEFAULT_PASS']
for svc in services.values():
    svc.pop('ports', None)
    svc.pop('container_name', None)
    svc['restart'] = 'no'
services['redis']['volumes'] = ['redis-data:/data']
services['mongo']['volumes'] = ['mongo-data:/data/db']
services['rabbit']['volumes'] = ['./enabled_plugins:/etc/rabbitmq/enabled_plugins:ro']
services['core-web']['environment']['ASPNETCORE_ENVIRONMENT'] = 'Production'
services['seeder']['build'] = './mysql-seed'
services['seeder']['volumes'] = ['./sql:/sql:ro']
services['seeder']['depends_on'] = ['core-web']
for name in ['serverbrowsing', 'qr', 'natneg', 'GP', 'SM', 'peerchat']:
    svc = games[name]
    svc.pop('env_file')
    svc['environment'].update(env)
    svc['restart'] = 'no'
    svc['depends_on'] = ['core-web']
    svc['volumes'] = ['./docker-support:/app-workdir:ro']
    svc['ports'] = ['127.0.0.1:' + port for port in svc['ports']]  # hold.sh replaces the address
    services[name] = svc
# The exact image versions this setup was tested with.
images = {
    'mysql': 'mysql@sha256:7dcddc01f13bab2f15cde676d44d01f61fc9f99fe7785e86196dfc07d358ae2b',
    'redis': 'redis@sha256:1a83f8503a70bf0197c8a1dbf96a12ade5954714e9170955cc6e9159431b7a71',
    'mongo': 'mongo@sha256:798193aa1672bb8afd04afd2d1cca5db88e9f2f4a269215e984fbb9ecebcdee5',
    'rabbit': 'rabbitmq@sha256:e582c0bc7766f3342496d8485efb5a1df782b5ce3886ad017e2eaae442311f69',
    'core-web': 'chcniz/openspy-web-backend@sha256:cfaa1bbeec0a547b7cd22c674800d63df79bacfc9de6b9caeb2be37902b5da61',
}
for name, svc in services.items():
    if name in images: svc['image'] = images[name]
    elif name != 'seeder': svc['image'] = 'chcniz/openspy-core@sha256:6b6f3e7905a7701ebdd0d1578836944d510d8ff099fd0f19813385147bdcc243'
for name in ['sql', 'docker-compose-support/mysql-seed']:
    shutil.copytree(web/name, out/Path(name).name, dirs_exist_ok=True)
shutil.copyfile(web/'docker-compose-support/enabled_plugins', out/'enabled_plugins')
shutil.copytree(core/'docker-support', out/'docker-support', dirs_exist_ok=True)
script = out/'sql/import.sh'
lines = script.read_text().splitlines()
script.write_text('\n'.join(l for l in lines if 'user_seed.sql' not in l).replace('curl -v', 'curl --retry 12 --retry-connrefused -fsS') + '\n')
for svc in services.values():
    assert all(p.startswith('127.0.0.1:') for p in svc.get('ports', []))
assert not any(services[n].get('ports') for n in ['mysql', 'redis', 'rabbit', 'mongo', 'core-web'])
cfg = {'name': sys.argv[4], 'services': services, 'volumes': {v: {} for v in ['mysqldb-data', 'redis-data', 'mongo-data']}}
(out/'compose.yaml').write_text(yaml.safe_dump(cfg, sort_keys=False))
print('Configured', len(services), 'services')
