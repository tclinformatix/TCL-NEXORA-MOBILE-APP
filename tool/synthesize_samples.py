#!/usr/bin/env python3
"""Fills in the answers the repository tests left empty.

Most repository tests answer `{}`: enough to prove the request, too little
for a page to show anything. For each such endpoint this reads which
repository method made the call (from the recording), the model that method
returns, and that model's `fromJson`, and writes an answer with every key the
model reads, filled with a plausible value for its name and type:

  NEXORA_RECORD_BACKEND=/tmp/rec flutter test test/repositories
  python3 tool/synthesize_samples.py /tmp/rec     # writes test/fixtures/synthesized_backend.json

An answer counts as empty when it is `{}` or an empty list, when its list of
records is, or when its texts are one-letter placeholders. Answers the tests
recorded with real data always win over these.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ID_RE = re.compile(r'/(\d+|[0-9a-fA-F]{8}-[0-9a-fA-F-]{27,})(?=/|$)')


def key(method, path):
    return f"{method} {ID_RE.sub('/{id}', path)}"


def balanced(s, i, open_ch, close_ch):
    """The text from s[i] (an opening bracket) to its closing bracket."""
    depth = 0
    for j in range(i, len(s)):
        if s[j] == open_ch:
            depth += 1
        elif s[j] == close_ch:
            depth -= 1
            if depth == 0:
                return s[i:j + 1]
    return s[i:]


# ── Models ──────────────────────────────────────────────────────────────────
classes = {}  # name -> (class body, fromJson body)
for f in (ROOT / 'lib').rglob('*.dart'):
    src = f.read_text(errors='ignore')
    for m in re.finditer(r'\bclass (\w+)(?:<[^>{]*>)?[^{;]*\{', src):
        body = balanced(src, m.end() - 1, '{', '}')
        fj = re.search(r'(?:factory\s+%s|static\s+%s(?:<[^>]*>)?\s+)\.?fromJson\s*\(' % (m.group(1), m.group(1)), body)
        if not fj:
            continue
        start = body.find('(', fj.end() - 1)
        params = balanced(body, start, '(', ')')
        rest = body[start + len(params):]
        if rest.lstrip().startswith('=>'):
            # An arrow body: up to the end of the expression.
            expr_start = start + len(params) + rest.find('=>') + 2
            depth = 0
            end = expr_start
            for j in range(expr_start, len(body)):
                c = body[j]
                if c in '([{':
                    depth += 1
                elif c in ')]}':
                    depth -= 1
                elif c == ';' and depth == 0:
                    end = j
                    break
            fbody = body[expr_start:end]
        else:
            b = rest.find('{')
            fbody = balanced(rest, b, '{', '}') if b >= 0 else ''
        classes[m.group(1)] = (body, fbody)


def field_type(cls_body, field):
    m = re.search(r'final\s+([\w<>?, ]+?)\s+%s\s*[;=]' % re.escape(field), cls_body)
    if m:
        return m.group(1).strip()
    m = re.search(r'(?:^|\s)([\w<>?, ]+?)\s+%s\s*;' % re.escape(field), cls_body)
    return m.group(1).strip() if m else None


def string_for(name):
    n = name.lower()
    if n.endswith('_at') or 'timestamp' in n:
        return '2026-12-01T09:00:00Z'
    if 'date' in n or n in ('from', 'to', 'day', 'start', 'end') or n.endswith(('_from', '_to', '_start', '_end')):
        return '2026-12-01'
    if 'time' in n or n.endswith(('_in', '_out')):
        return '09:00:00'
    if 'email' in n:
        return 'rahim@example.com'
    if 'phone' in n or 'mobile' in n:
        return '01711000000'
    if n == 'employee_id' or n.endswith('employee_id'):
        return 'TCL-0001'
    if n in ('id', 'pk', 'uuid') or n.endswith(('_id', '_uuid', '_pk')):
        return '1'
    if 'status' in n:
        return 'pending'
    if 'month' in n:
        return '2026-12'
    if 'year' in n:
        return '2026'
    if 'cost_center' in n:
        return 'Head Office'
    if any(w in n for w in ('amount', 'salary', 'rate', 'total', 'balance', 'price', 'cost', 'percent', 'quantity',
                            'hours', 'days', 'value', 'limit', 'tax', 'pay', 'deduction', 'allowance')):
        return '1000.00'
    if 'url' in n or 'link' in n or 'file' in n or 'image' in n or 'photo' in n or 'avatar' in n:
        return ''
    if 'code' in n:
        return 'C-001'
    if 'name' in n:
        return 'Rahim Uddin' if 'employee' in n or n in ('full_name', 'first_name') else 'Sample ' + n.replace('_', ' ')
    return 'Sample'


def int_for(name):
    n = name.lower()
    if n in ('id', 'pk') or n.endswith(('_id', '_pk')):
        return 1
    if 'year' in n:
        return 2026
    if 'month' in n:
        return 12
    if 'page' in n:
        return 1
    if 'count' in n or 'total' in n:
        return 2
    return 5


def value_for(type_, name, window, depth, seen):
    t = (type_ or '').replace('?', '').strip()
    # A single page: there is no next one.
    if name in ('next', 'previous', 'next_page', 'previous_page'):
        return None
    if name in ('count', 'total_count', 'total_pages', 'num_pages', 'page_size', 'current_page', 'total'):
        return 1 if 'page' in name and name != 'page_size' else (20 if name == 'page_size' else 1)
    w = window
    # A nested model, or a list of them.
    model = None
    for m in re.finditer(r'(\w+)\.fromJson', w):
        if m.group(1) in classes:
            model = m.group(1)
            break
    # A model's own list reader: `Model.listFrom(json['k'])`.
    lister = re.search(r'(\w+)\.\w*[Ll]ist\w*\(', w)
    if not model and lister and lister.group(1) in classes:
        model = lister.group(1)
    is_list = (t.startswith(('List<', 'Iterable<', 'Set<')) or 'as List' in w or '.map(' in w or 'List<' in w
               or bool(lister and lister.group(1) == model))
    is_map = t.startswith('Map<') or ('Map<String' in w and not model)
    if t.startswith(('List<', 'Iterable<', 'Set<')):
        inner = t[t.find('<') + 1:-1].strip()
        if inner in classes:
            model = inner
    if model and model not in seen and depth < 5:
        sample = model_sample(model, depth + 1, seen | {model})
        return [sample] if is_list else sample
    if is_map and name == 'signatory_details' and 'SignatoryDetailModel' in classes:
        return {'1': [model_sample('SignatoryDetailModel', depth + 1, seen | {'SignatoryDetailModel'})]}
    if is_map:
        return {'KEY_ONE': 'Label one', 'KEY_TWO': 'Label two'}
    if is_list:
        inner = t[t.find('<') + 1:-1] if '<' in t else ''
        if inner.startswith('int'):
            return [1]
        if inner.startswith('String'):
            return ['Sample']
        # What the list holds is not known: none is safer than a wrong one.
        return []
    if t == 'int' or re.search(r'jsonInt|as int|toInt\(|int\.(try)?[pP]arse', w):
        return int_for(name)
    if t in ('double', 'num') or re.search(r'jsonDouble|toDouble\(|as num|double\.(try)?[pP]arse', w):
        return 1000.5
    if t == 'bool' or re.search(r'jsonBool|as bool|== true|== 1\b', w):
        return True
    if t == 'DateTime' or 'DateTime.' in w:
        return string_for(name if ('date' in name or name.endswith('_at')) else name + '_at')
    if t and t in classes and t not in seen and depth < 5:
        return model_sample(t, depth + 1, seen | {t})
    return string_for(name)


_cache = {}


def model_sample(name, depth=0, seen=frozenset()):
    if name in _cache:
        return _cache[name]
    cls_body, fbody = classes[name]
    out = {}
    for m in re.finditer(r"\b(?:json|map|data|j)\[['\"](\w+)['\"]\]", fbody):
        k = m.group(1)
        if k in out:
            continue
        before = fbody[max(0, m.start() - 120):m.start()]
        after = fbody[m.end():m.end() + 160]
        # The field it fills: `field: <expr with json['k']>`.
        fm = re.search(r'(\w+)\s*:\s*[^:]*$', before)
        field = fm.group(1) if fm else None
        # Only this argument's expression, up to the next named argument.
        nxt = re.search(r',\s*\n\s*\w+\s*:', after)
        window = before[fm.start():] if fm else before[-40:]
        window += after[:nxt.start()] if nxt else after
        # Read into a local first: `final raw = json['k'] ...; ... raw.map(...)`.
        local = re.search(r'(?:final|var|[\w<>?, ]+)\s+(\w+)\s*=\s*$', before)
        if local:
            var = local.group(1)
            field = None
            window = after[:after.find(';') + 1] if ';' in after else after
            for use in re.finditer(r'\b%s\b' % re.escape(var), fbody[m.end():]):
                seg_start = m.end() + use.start()
                seg = fbody[max(0, seg_start - 80):seg_start + 160]
                window += ' ' + seg
                fm2 = re.search(r'(\w+)\s*:\s*[^:]*$', fbody[max(0, seg_start - 80):seg_start])
                if fm2 and field is None:
                    field = fm2.group(1)
        t = field_type(cls_body, field) if field else None
        out[k] = value_for(t, k, window, depth, seen)
    if depth == 0:
        _cache[name] = out
    return out


# ── Repositories: which model each method returns ──────────────────────────
returns = {}   # (repository class, method) -> return type
bodies = {}    # (repository class, method) -> source from the method on
parents = {}   # repository class -> (parent, its type arguments)
params = {}    # repository class -> type parameter names


def split_args(text):
    """`A, B<C, D>` -> ['A', 'B<C, D>']"""
    out, depth, cur = [], 0, ''
    for c in text:
        depth += (c == '<') - (c == '>')
        if c == ',' and depth == 0:
            out.append(cur.strip())
            cur = ''
        else:
            cur += c
    return out + [cur.strip()] if cur.strip() else out


for f in (ROOT / 'lib/repositories').rglob('*.dart'):
    src = f.read_text(errors='ignore')
    for c in re.finditer(r'\b(?:class|mixin) (\w+)(?:<([^{]*?)>)?\s*(?:(?:extends|with|on)\s+(\w+)(?:<([^{]*?)>)?)?[^{]*\{', src):
        name = c.group(1)
        body = balanced(src, c.end() - 1, '{', '}')
        params[name] = [p.split()[0] for p in split_args(c.group(2) or '')]
        if c.group(3):
            parents[name] = (c.group(3), split_args(c.group(4) or ''))
        found = list(re.finditer(r'Future<([\w<>?, ]+)>\s+(\w+)\s*\(', body))
        for i, m in enumerate(found):
            returns[(name, m.group(2))] = m.group(1).strip()
            end = found[i + 1].start() if i + 1 < len(found) else len(body)
            bodies[(name, m.group(2))] = body[m.end():end]


def lookup(repo, method):
    """The return type and source of [method], its own or inherited."""
    binding = {}
    for _ in range(6):
        if (repo, method) in returns:
            t = returns[(repo, method)]
            for k, v in binding.items():
                t = re.sub(r'\b%s\b' % re.escape(k), v, t)
            return t, bodies[(repo, method)], binding
        if repo not in parents:
            break
        parent, args = parents[repo]
        args = [re.sub(r'\b(\w+)\b', lambda m: binding.get(m.group(1), m.group(1)), a) for a in args]
        binding = dict(zip(params.get(parent, []), args))
        repo = parent
    return None, '', {}


def page_of_models(source):
    """A page of the first model the method's own code builds."""
    for m in re.finditer(r'(\w+)\.fromJson', source):
        if m.group(1) in classes:
            return {'count': 1, 'next': None, 'previous': None, 'total_pages': 1, 'results': [model_sample(m.group(1))]}
    return None


def answer_for(return_type):
    t = return_type.replace('?', '').strip()
    if t.startswith('List<'):
        inner = t[5:-1].strip()
        return [model_sample(inner)] if inner in classes else None
    outer = t.split('<')[0]
    if outer in classes:
        sample = model_sample(outer)
        inner = t[t.find('<') + 1:-1].strip() if '<' in t else None
        if inner in classes:
            # A generic page: its results are the inner model.
            for k, v in sample.items():
                if isinstance(v, list):
                    sample = {**sample, k: [model_sample(inner)]}
        return sample
    return None


PLACEHOLDERS = {'x', 'X', 'y', 'Y'}


def thin(have):
    """Whether a recorded answer is too little for a page to show anything."""
    if have in ({}, [], None):
        return True
    if isinstance(have, dict):
        lists = [v for k, v in have.items() if isinstance(v, list) and k in ('results', 'data', 'items', 'records')]
        if lists and not any(lists):
            return True

    def placeholder(v):
        if isinstance(v, dict):
            return any(placeholder(x) for x in v.values())
        if isinstance(v, list):
            return any(placeholder(x) for x in v)
        return v in PLACEHOLDERS if isinstance(v, str) else False

    return placeholder(have)


def merged(made, have):
    """The made-up answer, with what the recorded one has and it lacks."""
    if isinstance(made, dict) and isinstance(have, dict):
        return {**have, **{k: merged(v, have.get(k)) for k, v in made.items()}}
    if made in ([], {}) and have:
        return have
    return made


def main(rec):
    recorded = json.loads((ROOT / 'test/fixtures/sample_backend.json').read_text())
    out = {}
    for f in sorted(pathlib.Path(rec).glob('*.jsonl')):
        for line in f.read_text().splitlines():
            if not line.strip():
                continue
            row = json.loads(line)
            if row.get('method') != 'GET' or 'repository' not in row:
                continue
            k = key(row['method'], row['path'])
            if not thin(recorded.get(k)):
                continue
            rt, source, _ = lookup(row['repository'], row['call'])
            if not rt:
                continue
            sample = answer_for(rt) or page_of_models(source)
            if isinstance(sample, dict) and rt.startswith('List<'):
                sample = sample['results'] if recorded.get(k) == [] else sample
            if sample:
                out[k] = merged(sample, recorded.get(k))
    out = dict(sorted(out.items()))
    (ROOT / 'test/fixtures/synthesized_backend.json').write_text(json.dumps(out, indent=1, ensure_ascii=False))
    print(f'{len(out)} empty answers filled in from their models')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: python3 tool/synthesize_samples.py <recording folder>')
    main(sys.argv[1])
