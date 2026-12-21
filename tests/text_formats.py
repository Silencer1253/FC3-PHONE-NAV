# Parameter kinds from the built page: "s" for "%s" text elements, "n" for
# numeric text formats and every other controller (gates, movers, rotation).
# usage: python3 text_formats.py <elements.json> <out.txt>
import json, sys
E = json.load(open(sys.argv[1]))
kinds, errors = {}, []
for e in E:
    params = e.get('element_params') or []
    for c in e.get('controllers') or []:
        if c[0] == 'set_origin_to_cockpit_shape': continue
        name = params[c[1]]
        if c[0] == 'text_using_parameter':
            k = 's' if '%s' in e['formats'][c[2]] else 'n'
        else:
            k = 'n'
        if kinds.get(name, k) != k:
            errors.append('%s used as text and as a number (%s)' % (name, e['name']))
        kinds[name] = k
with open(sys.argv[2], 'w') as f:
    for name in sorted(kinds): f.write('%s %s\n' % (name, kinds[name]))
s = sum(1 for k in kinds.values() if k == 's')
print('text formats: %d parameters (%d text, %d numeric)' % (len(kinds), s, len(kinds) - s))
for x in errors[:20]: print('ERROR', x)
sys.exit(1 if errors else 0)
