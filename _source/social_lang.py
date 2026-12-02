"""Task 016: after translation, give each language its own pre-filled WhatsApp message (from content/social.json)."""
import os, json, glob
from urllib.parse import quote
ROOT = '/home/claude/ricarti-drywall-website'
S = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'content', 'social.json')))['whatsapp']
en = S['url'] + '?text=' + quote(S['message']['en'])
n = 0
for lang in ('pt', 'es', 'fr', 'it'):
    loc = S['url'] + '?text=' + quote(S['message'][lang])
    for f in glob.glob(os.path.join(ROOT, lang, '**', '*.html'), recursive=True):
        h = open(f, encoding='utf-8').read()
        if en in h:
            open(f, 'w', encoding='utf-8').write(h.replace(en, loc)); n += 1
print('whatsapp messages localized in', n, 'pages')
