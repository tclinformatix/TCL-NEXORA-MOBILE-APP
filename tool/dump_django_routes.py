# Writes every URL route of a Django project as the regex Django matches it
# (admin left out), for test/contract/backend_routes_test.dart. Run from the
# backend repo with its own venv and settings, e.g.:
#   DJANGO_SETTINGS_MODULE=tcl_hrm_api.settings.true_test PYTHONPATH=. \
#     .venv/bin/python ../Nexora\ -\ App/tool/dump_django_routes.py ../Nexora\ -\ App/test/contract/hrm_routes.json
# Resolving URLs imports the code only; no database is touched.
import json, sys, django
django.setup()
from django.urls import get_resolver, URLPattern, URLResolver

def rx(p):
    r = p.pattern.regex.pattern
    r = r[1:] if r.startswith('^') else r
    for end in ('\\Z', '$'):
        if r.endswith(end):
            r = r[: -len(end)]
    return r

def walk(patterns, prefix=''):
    for p in patterns:
        if isinstance(p, URLResolver):
            yield from walk(p.url_patterns, prefix + rx(p))
        elif isinstance(p, URLPattern):
            yield prefix + rx(p)

out = sorted({u for u in walk(get_resolver().url_patterns) if not u.startswith('admin/')})
with open(sys.argv[1], 'w') as f:
    json.dump(out, f, indent=0)
print(len(out), 'routes')
