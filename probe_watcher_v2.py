# probe_watcher_v2.py — la fiecare ckpt nou din CKDIR (env)
# ruleaza probe_chat.py si salveaza outputul in probes/probe_<step>.txt
# GPU0 daca are >5.5GB liberi, altfel CPU. La esec GPU -> retry CPU.
# La esec repetat (>=8) salveaza oricum cu marker GAVEUP in log.
import glob, os, re, subprocess, time

# configurare prin env — fara cai hardcodate
CKDIR = os.environ.get('CKDIR', './checkpoints')   # dir cu ckpt_*.pt
OUT   = os.environ.get('OUT', './probes')
PY    = os.environ.get('PYTHON', 'python3')
PROBE = os.environ.get('PROBE', './probe_chat.py') # scriptul tau de proba
STATE = os.path.join(OUT, '.probed')
FAILS = os.path.join(OUT, '.fails')
GPU_FREE_MIN = 5500  # MiB
MAX_FAILS = 8
os.makedirs(OUT, exist_ok=True)


def probed():
    try:
        return set(open(STATE).read().split())
    except Exception:
        return set()


def mark(f):
    with open(STATE, 'a') as fh:
        fh.write(os.path.basename(f) + '\n')


def fails_count(b):
    try:
        for line in open(FAILS):
            p = line.split()
            if len(p) == 2 and p[0] == b:
                return int(p[1])
    except Exception:
        pass
    return 0


def bump_fails(b):
    n = fails_count(b) + 1
    lines = []
    try:
        lines = [l for l in open(FAILS) if not l.startswith(b + ' ')]
    except Exception:
        pass
    lines.append('%s %d\n' % (b, n))
    open(FAILS, 'w').writelines(lines)
    return n


def gpu0_free():
    try:
        out = subprocess.check_output(
            ['nvidia-smi', '--query-gpu=memory.free',
             '--format=csv,noheader,nounits', '-i', '0'], timeout=10).decode()
        return int(out.strip().split()[0])
    except Exception:
        return 0


def run_probe(ckpt, dev):
    env = dict(os.environ)
    env['CUDA_VISIBLE_DEVICES'] = dev
    try:
        r = subprocess.run([PY, '-u', PROBE, ckpt], env=env,
                           capture_output=True, text=True, timeout=2400)
        return r.returncode, (r.stdout or '') + (r.stderr or '')
    except subprocess.TimeoutExpired:
        return -1, 'TIMEOUT'


def header(ckpt, dev, rc):
    return ('# probe %s | %s | device=%s rc=%s\n'
            % (os.path.basename(ckpt), time.strftime('%F %T'), dev, rc))


while True:
    try:
        cks = sorted(
            [f for f in glob.glob(CKDIR + '/ckpt_*.pt') if 'best' not in f],
            key=lambda f: int(re.search(r'(\d+)', os.path.basename(f)).group(1)))
        done = probed()
        for ck in cks:
            b = os.path.basename(ck)
            if b in done:
                continue
            step = re.search(r'(\d+)', b).group(1)
            dst = os.path.join(OUT, 'probe_%s.txt' % step)
            if os.path.exists(dst):
                mark(ck)
                continue
            if fails_count(b) >= MAX_FAILS:
                mark(ck)
                continue
            free = gpu0_free()
            dev = '0' if free >= GPU_FREE_MIN else ''
            rc, out = run_probe(ck, dev)
            if rc != 0 and dev == '0':        # GPU a picat -> incearca CPU
                rc, out = run_probe(ck, '')
                dev = 'cpu(fallback)'
            if rc == 0 or fails_count(b) + 1 >= MAX_FAILS:
                with open(dst, 'w') as fh:
                    fh.write(header(ck, dev, rc))
                    fh.write(out)
                mark(ck)
                print('[watcher] probed %s rc=%s dev=%s'
                      % (b, rc, dev), flush=True)
            else:
                bump_fails(b)
                print('[watcher] fail %s rc=%s dev=%s'
                      % (b, rc, dev), flush=True)
    except Exception as e:
        print('[watcher] err', e, flush=True)
    time.sleep(60)
